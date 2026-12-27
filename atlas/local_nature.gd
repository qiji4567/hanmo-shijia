extends Node3D

# Local metres: typical broadleaf 7–12 m, conifers 9–16 m, verge grasses
# 12–50 cm. The national map has its own symbols and level of detail.
const Region = preload("res://atlas/region_woodland.gd")
const Botany=preload("res://atlas/botany.gd")
const Meadow=preload("res://atlas/meadow_floor.gd")
const Wildlife=preload("res://atlas/local_wildlife.gd")
const TILE_METRES=68.0
var rng:=RandomNumberGenerator.new()
var wildlife
const Tracks=preload("res://atlas/meadow_tracks.gd")
# The dusk chase reaches z=125.84, inside the old clamped border.
# Keep both packs and the carcass inside the district pressure texture.
var tracks:=Tracks.new(Tracks.AREA.grow_side(SIDE_BOTTOM,8.))
# Keep the clearing's grazing history in place when walking to a distant
# bank. Only a 16 m square of additional pressure needs to follow the feet.
var verge:=Tracks.new(Rect2(-8.,-8.,16.,16.))
var soil:ShaderMaterial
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
var bark:=ShaderMaterial.new()
var willow_bark:ShaderMaterial
var blossoms:Node3D
var willow_leaf:=ShaderMaterial.new()
var granite:=ShaderMaterial.new()
var settlement_bounds:=Rect2()
var trunks:=preload("res://atlas/trunk_clearance.gd").new()
var beds:=Meadow.RockBeds.new()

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

func scatter(mesh:Mesh,mat:Material,instances:Array,begin:float,end:float,shadow:bool,parent:Node3D=self,cell_size:float=TILE_METRES, middle:Mesh=null, cut:float=0., bank:Dictionary={})->void:
	var tiles={}
	for pose in instances:
		var cell=Vector2i(floori(pose.origin.x/cell_size),floori(pose.origin.z/cell_size))
		if not tiles.has(cell): tiles[cell]=[]
		tiles[cell].append(pose)
	for cell in tiles:
		var transforms:Array=tiles[cell]
		var group=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=not bank.is_empty()
		mm.use_colors=mm.use_custom_data
		mm.mesh=mesh
		mm.instance_count=transforms.size()
		for i in transforms.size():
			mm.set_instance_transform(i,transforms[i])
			if mm.use_custom_data:
				mm.set_instance_color(i,Color.WHITE)
				mm.set_instance_custom_data(i,bank[transforms[i].origin])
		group.multimesh=mm
		group.material_override=mat
		group.visibility_range_begin=begin
		group.visibility_range_end=cut if middle else end
		group.visibility_range_end_margin=0. if middle else 5.
		if middle:
			var outer:=MultiMeshInstance3D.new()
			var copy:=MultiMesh.new()
			copy.transform_format=MultiMesh.TRANSFORM_3D
			copy.use_custom_data=mm.use_custom_data
			copy.use_colors=mm.use_colors
			copy.mesh=middle
			copy.instance_count=transforms.size()
			for i in transforms.size():
				copy.set_instance_transform(i,transforms[i])
				if copy.use_custom_data:
					copy.set_instance_color(i,Color.WHITE)
					copy.set_instance_custom_data(i,bank[transforms[i].origin])
			outer.multimesh=copy
			outer.material_override=mat
			outer.visibility_range_begin=cut
			outer.visibility_range_end=end
			outer.visibility_range_end_margin=5.
			outer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(outer)
		if not shadow: group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(group)

# A bent limb is sampled along a quadratic curve. Its side shoots attach to
# positions on this same curve so the bare crown stays connected in winter.
func willow_limb(b,root:Vector3,bend:Vector3,tip:Vector3,r0:float,r1:float,steps:int,sides:int,
		flex:float=0.,phase:float=0.)->Array[Vector3]:
	var points:Array[Vector3]=[]
	var widths:Array[float]=[]
	for j in steps+1:
		var t:=float(j)/steps
		points.append(root.lerp(bend,t).lerp(bend.lerp(tip,t),t))
		widths.append(lerpf(r0,r1,t))
	willow_stem(b,points,widths,sides,flex,phase)
	return points

static func willow_joint(points:Array[Vector3],fraction:float)->Vector3:
	var at:=clampf(fraction,0.,1.)*(points.size()-1)
	var first:=mini(floori(at),points.size()-2)
	return points[first].lerp(points[first+1],at-first)

# Adjacent sections use the same ring at a bend. This also keeps the bark
# closed on a leaning trunk when it changes direction.
func willow_stem(b,points:Array,widths:Array,sides:int,flex:float=0.,phase:float=0.)->void:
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
				var u := float(floori(float(v)/sides))/(points.size()-1)
				b.bark.set_uv2(Vector2(flex*u*u,phase))
				b.bark.add_vertex(vertices[v])

func willow_spray(b,fine,gen:RandomNumberGenerator,base:Vector3,out:Vector3,side:Vector3,u:float,phase:float)->void:
	var spread:=side*gen.randf_range(-.105,.105)+out*gen.randf_range(.06,.17)
	var length:=minf(base.y-.04,gen.randf_range(.14,.47)*(1.+.12*u))
	var hook:=base+spread+Vector3.UP*gen.randf_range(.035,.115)
	var tail:=base+spread*1.35-Vector3.UP*length
	b.bark.set_color(Color(.85,.85,.85))
	var flex:=minf(1.,length/.53)
	var stalk:=willow_limb(b,base,hook,tail,.0037,.0011,4,3,flex,phase)
	var mid:=stalk[2]
	var spur:=mid+spread*.29+side*gen.randf_range(-.05,.05)-Vector3.UP*length*.43
	var knee:=stalk[3]
	fine.shoot(mid,knee,tail,spur,flex,phase)
	b.branch(mid,spur,.0024,.00085,3,flex*.25,flex*.83,phase)
	b.sprig((mid+tail)*.5,side*.084,(mid-tail)*.5,Vector2.ZERO,gen.randf_range(.79,1.),flex*.25,flex,phase)
	b.sprig((mid+spur)*.5,out*.081,(mid-spur)*.5,Vector2.ZERO,.94,flex*.25,flex*.83,phase)

func willow(seed_value:int)->Array:
	var fine:=preload("res://atlas/willow_blades.gd").new()
	var b:=Botany.new()
	var gen:=RandomNumberGenerator.new()
	gen.seed=seed_value
	var ends:=RandomNumberGenerator.new()
	ends.seed=seed_value+8381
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
		var limb:=willow_limb(b,start,bend,shoulder,.031-.0035*segment,.006,8,6)
		var forks:=gen.randi_range(3,5)
		for j in forks:
			var at:=(j+gen.randf_range(.40,.92))/forks
			var crotch:=willow_joint(limb,at)
			var fan:=gen.randf_range(.12,.31)*(-1. if j%2 else 1.)
			var forward:=out*gen.randf_range(.09,.22)+side*fan
			var arc:=crotch+forward*.37+Vector3.UP*gen.randf_range(.14,.25)
			var tip:=crotch+forward+Vector3.UP*gen.randf_range(.03,.19)
			b.bark.set_color(Color(.40,.40,.40))
			var fork:=willow_limb(b,crotch,arc,tip,.011,.003,6,4)
			var sprays:=gen.randi_range(2,4)
			for k in sprays:
				var u:=(k+gen.randf_range(.40,.90))/sprays
				if k==sprays-1:u=1.
				var base:=willow_joint(fork,u)
				willow_spray(b,fine,gen,base,out,side,u,azimuth*1.67+j*.87+k*.52)
		# Do not consume the layout random stream when adding terminal growth.
		for tip_id in 3:
			var turn:=out.rotated(Vector3.UP,.72*(tip_id-1)+ends.randf_range(-.19,.19))
			willow_spray(b,fine,ends,shoulder,turn,Vector3(-turn.z,0.,turn.x),1.,azimuth+41.+tip_id)
	# Taper the main leader into a fan above the last lateral fork.
	for j in 5:
		var angle:=j*2.39996+azimuth
		var out:=Vector3(cos(angle),0.,sin(angle))
		var side:=Vector3(-out.z,0.,out.x)
		var top:Vector3=spine[-1]
		var end:=top+out*ends.randf_range(.19,.38)+Vector3.UP*ends.randf_range(.08,.25)
		var hook:=top+.089*out+Vector3.UP*.31
		b.bark.set_color(Color(.39,.39,.39))
		var fan:=willow_limb(b,top,hook,end,.007,.0028,5,4)
		for k in 4:
			var u:=.43+.19*k
			willow_spray(b,fine,ends,willow_joint(fan,u),out,side,u,angle*1.34+57.+k*.85)
	return [b.bark.commit(),b.foliage.commit(),fine.finish()]

func vegetation(land=null)->void:
	deciduous_crowns=Node3D.new()
	add_child(deciduous_crowns)
	blossoms=Node3D.new()
	add_child(blossoms)
	canopy.shader=preload("res://atlas/local_leaves.gdshader")
	canopy.set_shader_parameter("sprigs",preload("res://atlas/foliage_sprigs.png"))
	canopy.set_shader_parameter("broadleaf",preload("res://atlas/surfaces/oak_leaves.png"))
	canopy.set_shader_parameter("needles",preload("res://atlas/surfaces/spruce_bough.png"))
	evergreen_leaf = canopy.duplicate()
	evergreen_leaf.set_shader_parameter("season_tint", Color("#386d50"))
	needles=canopy.duplicate()
	needles.set_shader_parameter("season_tint",Color("#63865d"))
	willow_leaf=canopy.duplicate()
	willow_leaf.set_shader_parameter("sprigs",preload("res://atlas/willow_spray.png"))
	willow_leaf.set_shader_parameter("willow",true)
	willow_leaf.set_shader_parameter("season_tint",Color("#799756"))
	bark.shader=preload("res://atlas/local_bark.gdshader")
	bark.set_shader_parameter("bark_map",preload("res://luoyang/bark_willow_Diffuse.jpg"))
	willow_bark=bark.duplicate()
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
			if GateStories.SLOTS.has(town):
				# Preserve seeded plant indices for old field notes.
				if absf(x)<24. and z>48. and z<91.: continue
			elif absf(x)<34. and z>42. and z<108.: continue
			add_tree(locations,species,Vector3(x,0,z))
	# Mature roadside elms and willows create a frame without blocking the gate view.
	var gates := [Vector3(-36.,0,68.),Vector3(38.,0,72.),Vector3(-32.,0,88.),Vector3(34.,0,96.),Vector3(-28.,0,112.),Vector3(30.,0,118.)]
	# Named trees remain at the original journal sites.
	if GateStories.SLOTS.has(town):
		var slot:int = GateStories.SLOTS[town]
		gates[slot] = Vector3(-14.,0,56.) if slot==0 else Vector3(17.4,0,62.)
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
	var contacts: Array=[]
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
		for t:Transform3D in locations[variety]:
			var r:=t.basis.y.length()*.38
			contacts.append(place(t.origin+Vector3.UP*.013,Vector3(r,1.,r),0.))
		scatter(mesh[0],willow_bark if willow_form else bark,locations[variety],0.,170.,true)
		if conifer:
			scatter(Botany.new().distant_trunk(),bark,locations[variety],170.,0.,false)
		else:
			scatter(Botany.new().distant_boughs(willow_form),bark,locations[variety],170.,0.,false)
		if willow_form:
			scatter(mesh[2],leaves,locations[variety],0.,21.,false,parent,7.)
		scatter(mesh[1],leaves,locations[variety],0.,170.,true,parent)
		scatter(distant,leaves,locations[variety],170.,0.,false,parent)
	var shade:=ShaderMaterial.new()
	shade.shader=preload("res://atlas/country_contact.gdshader")
	scatter(PlaneMesh.new(),shade,contacts,0.,105.,false)

func add_tree(locations:Array,variety:int,point:Vector3)->int:
	# Geometry units differ by species. Scale to the target trunk and crown height.
	var height=rng.randf_range(8.,15.) if variety in [2,3] else rng.randf_range(6.5,11.6)
	var native_height=1.68 if variety in [2,3] else (1.34 if variety in [4,5,7] else 1.53)
	var size=height/native_height
	locations[variety].append(place(point,Vector3(size*rng.randf_range(.90,1.10),size,size),rng.randf()*TAU))

	trunks.add(point,size*(.058 if variety in [2,3] else .067))
	return field_plants.add_plant(TREE_NAMES[variety], point)

# The original coarse scatter also supplies journal IDs. A separate seeded
# understory fills in the gaps without changing those IDs or the tree layout.
func meadow_floor(seed_value:int) -> void:
	var local := RandomNumberGenerator.new()
	local.seed=seed_value+847
	var density := FastNoiseLite.new()
	density.seed=seed_value+118
	density.frequency=.22
	var cover:Array=[]
	var blooms:Array=[]
	for i in 22300:
		var x := local.randf_range(-69.,46.)
		var z := local.randf_range(50.,110.)
		if not allowed(x,z,.3): continue
		var track := (sin(z*.006)*22.+sin(z*.016)*3.)*smoothstep(60.,220.,z)
		if absf(x-track)<5.7: continue
		var lush := smoothstep(-.54,.46,density.get_noise_2d(x,z))
		if local.randf()>.38+.76*lush: continue
		var size := local.randf_range(.82,1.36)
		var high := local.randf_range(.50,1.05)*(.63+.93*lush)
		var pose:=place(Vector3(x,0,z),Vector3(size,high,size),local.randf()*TAU)
		if beds.clear_at(Vector2(x,z),.32*size): cover.append(pose)
		if lush>.32 and local.randf()<.12:
			var flower:=place(Vector3(x,0,z),Vector3.ONE*local.randf_range(.7,1.3),local.randf()*TAU)
			if beds.clear_at(Vector2(x,z),.70*flower.basis.y.length()): blooms.append(flower)
	var low:=Meadow.new().tuft(850,true)
	scatter(low,meadow,cover,0.,34.,false,self,12.,Meadow.new().middle(850,true,low),17.)
	var flowers:=Meadow.new().blossoms(531)
	scatter(flowers,meadow,blooms,0.,31.,false,blossoms,16.,Meadow.new().middle_blossoms(531,flowers),17.)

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
		var slopes:={}
		for i in 155:
			var patch_z:=rng.randf_range(-215.,115.)
			var side:float=-1. if i%2 else 1.
			var bank_width:=rng.randf_range(28.,36.)
			for j in 12:
				var z:=patch_z+rng.randfn(0.,2.4)
				if absf(z+65.)<5.: continue
				var x:float=land.river_x(z)+side*(bank_width+rng.randfn(0.,1.15))
				var point:=Vector3(x,land.drawn_height_at(x,z),z)
				# Estimate the drawn bank plane once per clump. Both distances
				# share these gradients and all the root positions.
				var dx:float=land.drawn_height_at(x+.5,z)-point.y
				var dz:float=land.drawn_height_at(x,z+.5)-point.y
				slopes[point]=Color(.5+dx,.5+dz,.23,1.)
				var scale_value:=rng.randf_range(1.3,2.3)
				sedges.append(place(point,Vector3(scale_value,scale_value*Meadow.BANK_VERTICAL_SCALE,scale_value),rng.randf()*TAU))
		var near:=Meadow.new().sedges(12)
		var far:=Meadow.new().sedges(3)
		far.custom_aabb=near.get_aabb()
		scatter(near,meadow,sedges,0.,155.,false,self,16.,far,21.,slopes)
	meadow.set_shader_parameter("meadow_marks",tracks.texture)
	meadow.set_shader_parameter("previous_bend",tracks.earlier)
	meadow.set_shader_parameter("verge_previous",verge.earlier)
	soil=land.ground_material if land!=null else null
	for mat in [meadow,soil]:
		if mat!=null:
			mat.set_shader_parameter("verge_marks",verge.texture)
			mat.set_shader_parameter("verge_origin",verge.area.position)
	granite=ShaderMaterial.new()
	granite.shader=preload("res://atlas/local_rock.gdshader")
	beds.cells.clear()
	for batch in rocks: beds.add(batch)
	for i in 3:
		beds.relocate(plants[i],func(p:Vector2):return allowed(p.x,p.y,.45))
		field_plants.add_plant_batch("野花" if i == 2 else "野草", plants[i])
		var shape:=Meadow.new().tuft(1721+i*55,false)
		scatter(shape,meadow,plants[i],0.,70.,false,self,22.,Meadow.new().middle(1721+i*55,false,shape),29.)
		if i==2:
			var flowers:=Meadow.new().blossoms(1732)
			scatter(flowers,meadow,plants[i],0.,42.,false,blossoms,24.,Meadow.new().middle_blossoms(1732,flowers),22.)
		scatter(Botany.new().rock(935+i),granite,rocks[i],0.,190.,true)

func build(seed_value:int, town_or_land:Variant="", land=null, stones:Array[Rect2]=[])->void:
	if town_or_land is String:
		town = town_or_land
	else:
		land = town_or_land
		town = ""
	tracks.clear()
	verge.clear()
	trunks.grid.clear()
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
	meadow_floor(seed_value)
	wildlife=Wildlife.new()
	wildlife.trunks=trunks
	wildlife.pasture_stones=stones
	add_child(wildlife)
	wildlife.build(seed_value+229,town)
	animate(0.,0.)

func press_verge(dt:float, observer:Vector3) -> void:
	var point:=Vector2(observer.x,observer.z)
	var outside:=observer.is_finite() and not tracks.area.grow(-1.).has_point(point)
	if not outside and verge.cells.is_empty() and verge.blend>=1.:
		verge.previous=Vector3.INF
		return
	if outside and not verge.area.grow(-4.).has_point(point):
		if verge.recenter(point,4.):
			verge.flush()
			for mat in [meadow,soil]:
				if mat!=null:mat.set_shader_parameter("verge_origin",verge.area.position)
	verge.tick(dt,wildlife.history.hour,observer if outside else Vector3.INF)
	if verge.texture_dirty:verge.flush()
	meadow.set_shader_parameter("verge_blend",verge.blend)

func animate(elapsed:float,dt:float,observer:Vector3 = Vector3.INF)->void:
	if wildlife:
		wildlife.animate(elapsed,dt,observer)
		tracks.update(wildlife,dt,observer)
		press_verge(dt,observer)
		meadow.set_shader_parameter("bend_blend",tracks.blend)
		var food := float(wildlife.population.get("range_state",{}).get("food",100))
		meadow.set_shader_parameter("browse",clampf(food*.014,0.,1.))



func set_wind(direction:Vector2) -> void:
	if wildlife!=null:wildlife.roost_material.set_shader_parameter("plant_wind",direction)
	for material in [bark,willow_bark,canopy,willow_leaf,needles,evergreen_leaf,meadow]:
		material.set_shader_parameter("plant_wind",direction)

func set_climate(season:int, weather:Dictionary)->void:
	var seasons=[Color("#6e8c4e"),Color("#557346"),Color("#b4904c"),Color("#746f5d")]
	var tint:Color=seasons[clampi(season,0,3)]
	if weather.has("term_index"):
		tint=tint.lerp(Color(preload("res://atlas/almanac.gd").GRASS[weather.term_index]),0.48)
	var snow=clampf(weather.get("snow",0.),0.,1.)
	var damp=clampf(weather.get("wetness",0.),0.,1.)
	deciduous_crowns.visible=season!=3
	blossoms.visible=season<2
	var wind:Vector2=weather.get("surface_wind",weather.get("wind",Vector2.ZERO))
	if wildlife!=null:
		wildlife.roost_material.set_shader_parameter("snow",snow)
		wildlife.roost_material.set_shader_parameter("damp",damp)
		for group in [wildlife.animals,wildlife.wolves,wildlife.pups]:
			for member:Dictionary in group:
				if member.has("body"): member.rig.weather_coat(season,damp,wind)
	if wildlife!=null and wildlife.avian!=null:
		wildlife.avian.perch.weather(wind,damp,snow,tint)
	set_wind(wind)
	for leaf in [canopy,willow_leaf]:
		leaf.set_shader_parameter("season_tint",tint)
	for leaf in [bark,willow_bark,canopy,willow_leaf,needles,evergreen_leaf]:
		leaf.set_shader_parameter("snow",snow)
		leaf.set_shader_parameter("damp",damp)
	meadow.set_shader_parameter("snow",snow)
	meadow.set_shader_parameter("dormancy",preload("res://atlas/seasonal_climate.gd").GRASS_DORMANCY[season])
	meadow.set_shader_parameter("blade_water",float(weather.get("blade_water",0.)))
	meadow.set_shader_parameter("damp",damp)
	granite.set_shader_parameter("snow",snow)
	granite.set_shader_parameter("damp",damp)


