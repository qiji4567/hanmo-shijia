extends Node3D

# Each patch is 512 metres wide. Recreated tiles use the same seed and sample
# the same ground as the camera, roads and fields.
const Botany = preload("res://atlas/botany.gd")
const Carp = preload("res://atlas/river_carp.gd")
const Fauna = preload("res://atlas/country_fauna.gd")
const Geo = preload("res://atlas/map_geography.gd")
const HABITATS = preload("res://atlas/habitat_atlas.gd").LABELS
const Builder = preload("res://atlas/local_mesh_builder.gd")
const Wildlife = preload("res://atlas/local_wildlife.gd")
const FieldSpecies = preload("res://atlas/field_species.gd")
const Populations = preload("res://atlas/field_populations.gd")
const CountryBotany = preload("res://atlas/country_botany.gd")
const LEAF_COLORS := [Color("#738954"), Color("#566c43"), Color("#a18150"), Color("#746e5a")]
const HERB_COLORS := [Color("#647441"), Color("#5e693b"), Color("#91825a"), Color("#807561")]
static var shapes := {}
static var plant_materials:Dictionary[String,ShaderMaterial] = {}

var ground
var settlement
var random := RandomNumberGenerator.new()
var leaf_material:ShaderMaterial
var pine_material:ShaderMaterial
var reed_material:ShaderMaterial
var grass_material:ShaderMaterial
var flower_material:ShaderMaterial
var rock_material:ShaderMaterial
var deciduous:Node3D
var bark_material:ShaderMaterial
var flowers:Node3D
var herd: Array = []
var specimens: Array[Dictionary] = []
var birds: Array = []
var fish: Array = []
var elapsed := 0.0
var fauna: Fauna
var last_world_hour := -1.0
var climate_key := Vector4i(-1,-1,-1,-1)
var last_wind := Vector2.INF
var world_seed := 0
var world_cell := Vector2i.ZERO
var field_plants = preload("res://atlas/field_observations.gd").new()
var grass_cells := {}
var beds:=preload("res://atlas/meadow_floor.gd").RockBeds.new()
var grass_queue: Array[Vector2i] = []
var grass_focus := Vector2i(9999,9999)

static func prepare_assets() -> void:
	if not plant_materials.is_empty(): return
	make_library()
	for setup in [
		["leaf",preload("res://atlas/country_canopy.gdshader")],
		["reed",preload("res://atlas/local_grass.gdshader")],
		["grass",preload("res://atlas/country_grass.gdshader")],
		["rock",preload("res://atlas/local_rock.gdshader")],
	]:
		var material := ShaderMaterial.new()
		material.shader = setup[1]
		plant_materials[setup[0]] = material
	var sprigs = preload("res://atlas/foliage_sprigs.png")
	plant_materials.leaf.set_shader_parameter("needles",preload("res://atlas/surfaces/spruce_bough.png"))
	plant_materials.leaf.set_shader_parameter("broadleaf",preload("res://atlas/surfaces/oak_leaves.png"))
	plant_materials.grass.set_shader_parameter("atlas",sprigs)
	FieldSpecies.prepare_materials()

static func make_library() -> void:
	if not shapes.is_empty():
		return
	var tree := CountryBotany.broadleaf(383,false)
	var pine := Botany.new().tree(true, 941)
	shapes["tree_trunk"] = tree[0]
	shapes["pine_trunk"] = pine[0]
	shapes["far_trunk"] = Botany.new().distant_trunk()
	shapes["leaf"] = tree[1]
	shapes["pine"] = pine[1]
	shapes["far_leaf"] = CountryBotany.broadleaf(383,true)[1]
	shapes["far_pine"] = Botany.new().distant_tree(true)
	shapes["limbs"] = Botany.new().distant_boughs()
	shapes["rock"] = Botany.new().rock(718)
	shapes["grass"] = CountryBotany.grass_tussock()
	shapes["near_tussock"] = CountryBotany.grass_tussock(true)
	shapes.grass.custom_aabb=shapes.near_tussock.get_aabb()
	shapes["sward"] = preload("res://atlas/meadow_floor.gd").new().tuft(850,true)
	shapes["middle_grass"] = preload("res://atlas/meadow_floor.gd").new().middle(850,true,shapes.sward)
	shapes["blossom"] = preload("res://atlas/meadow_floor.gd").new().blossoms(531)
	shapes["flowers"] = Botany.new().grass(true)
	# Culms, blade fans and paired seed heads give reeds a different outline
	# from the grass clumps at a distance of a few metres.
	var reeds := Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 287
	for i in 11:
		var foot := Vector3(rng.randf_range(-0.54,0.54),0,rng.randf_range(-0.45,0.45))
		var tip := foot + Vector3(rng.randf_range(-0.13,0.13),rng.randf_range(0.85,1.85),0.1)
		reeds.tube(foot, tip, 0.012, 0.006, Color("#96aa61"), 3)
		reeds.tube(tip, tip + Vector3(0.025,0.18,0), 0.028, 0.012, Color("#95774f"), 4)
		for side in [-1,1]:
			var start := foot.lerp(tip,0.31)
			var mid := start + Vector3(0.22 * side,0.33,0.05)
			reeds.tri(start, mid + Vector3.BACK * 0.03, mid - Vector3.BACK * 0.03, Color("#839951"))
			reeds.tri(mid - Vector3.BACK * 0.03, mid + Vector3.BACK * 0.03, mid + Vector3(0.24 * side,0.06,0.1), Color("#9ca45a"))
	shapes["reeds"] = reeds.finish()
	var animals := Wildlife.new()
	shapes["deer"] = animals.torso()
	shapes["stag"] = animals.head(true)
	shapes["doe"] = animals.head(false)
	for hind in [false,true]:
		var leg := SurfaceTool.new()
		leg.append_from(animals.upper_leg(hind),0,Transform3D.IDENTITY)
		leg.append_from(animals.lower_leg(hind),0,Transform3D(Basis.IDENTITY,Vector3(-0.092 if hind else 0.028,-0.36,0)))
		shapes["hindleg" if hind else "foreleg"] = leg.commit()
	shapes["bird"] = animals.bird_body()
	shapes["left"] = animals.wing(-1)
	shapes["right"] = animals.wing(1)
	var feet := Builder.new()
	for side in [-1,1]:
		var heel := Vector3(-0.08,-0.32,side * 0.04)
		feet.tube(Vector3(-0.1,-0.03,side * 0.04),heel,0.012,0.009,Color("#685b42"),4)
		for toe in [-1,1]:
			feet.tube(heel,heel + Vector3(0.1,0,toe * 0.04),0.009,0.002,Color("#685b42"),4)
	shapes["feet"] = feet.finish()
	shapes["ripple"] = Carp.wake_mesh()
	var foam := ShaderMaterial.new()
	foam.shader = preload("res://atlas/carp_wake.gdshader")
	shapes["foam"] = foam
	animals.free()
	var coat := StandardMaterial3D.new()
	coat.vertex_color_use_as_albedo = true
	coat.vertex_color_is_srgb = true
	coat.cull_mode = BaseMaterial3D.CULL_DISABLED
	coat.roughness = 0.92
	coat.albedo_color = Color("#b3a799")
	shapes["coat"] = coat
	var pelt := ShaderMaterial.new()
	pelt.shader = preload("res://atlas/country_pelt.gdshader")
	shapes["pelt"] = pelt
	var spotted:ShaderMaterial = pelt.duplicate()
	spotted.set_shader_parameter("spots",true)
	shapes["spotted"] = spotted
	var bark := ShaderMaterial.new()
	bark.shader = preload("res://atlas/local_bark.gdshader")
	bark.set_shader_parameter("bark_map",preload("res://luoyang/bark_willow_Diffuse.jpg"))
	shapes["bark"] = bark
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://atlas/country_contact.gdshader")
	shapes["contact_mat"] = shade
	shapes["contact"] = PlaneMesh.new()

func build(land, cell:Vector2i, seed_value:int, town) -> void:
	for step in build_steps(land,cell,seed_value,town): step.call()

func build_steps(land,cell:Vector2i,seed_value:int,town) -> Array[Callable]:
	var cover := {"trees":[],"pines":[],"shrubs":[],"rock":[],"reeds":[],"grass":[],"flowers":[]}
	var grazing: Array[Vector2] = []
	var banks: Array[Vector2] = []
	var pools: Array[Vector2] = []
	var stations := {}
	var steps: Array[Callable] = [prepare_build.bind(land,cell,seed_value,town)]
	for row in range(0,9,3):
		steps.append(sample_cover.bind(row,cover,grazing,banks,pools,stations))
	steps.append(publish_cover.bind(cover))
	steps.append(place_common_wildlife.bind(cover,grazing,banks,pools))
	steps.append(place_specimens.bind(stations))
	steps.append(finish_build)
	return steps

func prepare_build(land,cell:Vector2i,seed_value:int,town) -> void:
	ground = land
	settlement = town
	world_seed = seed_value
	world_cell = cell
	if "grid_offset" in land:
		world_cell += Vector2i(land.grid_offset)
	random.seed = hash([seed_value, world_cell.x, world_cell.y])
	prepare_assets()
	deciduous = Node3D.new()
	add_child(deciduous)
	leaf_material = plant_materials.leaf.duplicate()
	pine_material = leaf_material.duplicate()
	pine_material.set_shader_parameter("season_tint",Color("#456b51"))
	reed_material = plant_materials.reed.duplicate()
	grass_material = plant_materials.grass.duplicate()
	bark_material = shapes.bark.duplicate()
	flowers = Node3D.new()
	add_child(flowers)
	flower_material = grass_material.duplicate()
	flower_material.set_shader_parameter("flowers",true)
	rock_material = plant_materials.rock.duplicate()

func sample_cover(first_row:int,cover:Dictionary,grazing:Array[Vector2],banks:Array[Vector2],pools:Array[Vector2],stations:Dictionary) -> void:
	for row in range(first_row,first_row+3):
		for col in 9:
			var centre := Vector2((col + random.randf_range(0.25,0.75)) * 512.0/9.0 - 256.0,
				(row + random.randf_range(0.25,0.75)) * 512.0/9.0 - 256.0)
			var biome := habitat(centre)
			if available(centre):
				var field_kind := biome
				if biome == "water":
					field_kind = Populations.habitat(ground,Vector2(position.x,position.z)+centre)
				if not stations.has(field_kind): stations[field_kind] = []
				stations[field_kind].append(centre)
			if biome == "water":
				if not ground.fish_species_at(position.x+centre.x,position.z+centre.y).is_empty():
					pools.append(centre)
				continue
			if biome == "shore":
				banks.append(centre)
			elif biome in ["plain","woodland","steppe"]:
				grazing.append(centre)
			plant_patch(centre,biome,cover)

func publish_cover(cover:Dictionary) -> void:
	beds.cells.clear()
	beds.add(cover.rock)
	beds.relocate(cover.flowers,func(p:Vector2):return available(p) and habitat(p) in ["plain","shore","woodland"],height)
	var plant_types := {"trees":"阔叶树", "pines":"松树", "shrubs":"灌丛", "reeds":"芦苇", "grass":"野草", "flowers":"野花"}
	for key in plant_types:
		field_plants.add_plant_batch(plant_types[key], cover[key])
	if settlement != null and "farm_state" in settlement:
		preload("res://atlas/field_crop.gd").register(field_plants,settlement.field_crops,settlement.farm_state)
	var wood: Array = cover.trees + cover.pines + cover.shrubs
	var crowns: Array = cover.trees + cover.shrubs
	scatter("tree_trunk",bark_material,crowns,self,0,530)
	scatter("limbs",bark_material,crowns,self,530,1450)
	scatter("pine_trunk",bark_material,cover.pines,self,0,530)
	scatter("far_trunk",bark_material,cover.pines,self,530,0)
	var contacts: Array = []
	for t:Transform3D in wood:
		var r := t.basis.y.length()*.48
		var p := Vector2(t.origin.x,t.origin.z)
		var dx := (height(p+Vector2(r,0))-height(p-Vector2(r,0)))*.5
		var dz := (height(p+Vector2(0,r))-height(p-Vector2(0,r)))*.5
		contacts.append(Transform3D(Basis(Vector3(r,dx,0),Vector3.UP,Vector3(0,dz,r)),t.origin+Vector3.UP*.065))
	scatter("contact",shapes.contact_mat,contacts,self,0,500)
	scatter("leaf",leaf_material,crowns,deciduous,0,530)
	scatter("far_leaf",leaf_material,crowns,deciduous,530,0)
	scatter("pine",pine_material,cover.pines,self,0,530)
	scatter("far_pine",pine_material,cover.pines,self,530,0)
	scatter("rock",rock_material,cover.rock,self,0,680)
	scatter("reeds",reed_material,cover.reeds,self,0,640)
	scatter("grass",grass_material,cover.grass,self,0,440)
	scatter("flowers",flower_material,cover.flowers,flowers,0,440)

func place_common_wildlife(cover:Dictionary,grazing:Array[Vector2],banks:Array[Vector2],pools:Array[Vector2]) -> void:
	grazing.sort_custom(near_origin)
	banks.sort_custom(near_origin)
	# Flocks select banks, deer use woodland glades and the margins of fields.
	if not grazing.is_empty() and (not cover.pines.is_empty() or random.randf() < 0.48):
		make_herd(grazing)
	if not banks.is_empty():
		make_flock(banks)
	if not pools.is_empty() and (not banks.is_empty() or random.randf() < 0.18):
		pools.sort_custom(near_origin)
		make_school(pools)
	var longitude := Geo.CLOCK_LONGITUDE
	if ground.has_method("to_map"):
		longitude = Geo.longitude(ground.to_map(Vector2(position.x,position.z)).x)
	for i in herd.size():
		_tag(herd[i],"鹿",i,herd[i].home,longitude)
		herd[i].watering = _water_access(herd[i].home,pools)
	for i in birds.size(): _tag(birds[i],"水鸟",i,birds[i].roost,longitude)
	for i in fish.size():
		var ring: Vector3 = fish[i].ring.position
		_tag(fish[i],fish[i].species,i,Vector2(ring.x,ring.z),longitude)

func finish_build() -> void:
	elapsed = random.randf_range(0.0,65.0)
	present(0,0,10,{})

func place_specimens(stations:Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed,world_cell.x,world_cell.y,"field"])
	var lonlat := Vector2.INF
	if ground.has_method("to_map"):
		var map:Vector2 = ground.to_map(Vector2(position.x,position.z))
		lonlat = Vector2(103.+map.x/2.8,34.-map.y/2.4)
	var chapter := {}
	if lonlat.is_finite():
		chapter = preload("res://atlas/ecosystem_chapters.gd").site_near(lonlat, 2.5)
	for biome in stations:
		var sites:Array = stations[biome]
		sites.sort_custom(near_origin)
		var pool:Array = FieldSpecies.POOLS[biome].duplicate()
		if lonlat.is_finite():
			pool = pool.filter(func(id:String): return Populations.in_range(id,lonlat))
		# Named ecosystem chapters keep their food-web species near the front of the budget.
		if not chapter.is_empty():
			var preferred: Array = []
			var rest: Array = []
			for id in pool:
				if id in chapter.species:
					preferred.append(id)
				else:
					rest.append(id)
			pool = preferred + rest
		var chapter_count := preferred_count(pool,chapter) if not chapter.is_empty() else 0
		var budget := mini(pool.size(),maxi(chapter_count,ceili(sites.size()/12.)+2))
		if chapter_count == 0:
			for i in range(pool.size()-1,0,-1):
				var j := rng.randi_range(0,i)
				var id:String = pool[j]
				pool[j] = pool[i]
				pool[i] = id
		var next_site := 0
		for i in budget:
			for attempt in mini(3,sites.size()-next_site):
				var records := Populations.place(self,ground,pool[i],sites[next_site],biome,rng,available)
				next_site += 1
				if records.is_empty(): continue
				specimens.append_array(records)
				break

func preferred_count(pool:Array, chapter:Dictionary) -> int:
	var n := 0
	for id in pool:
		if id in chapter.species:
			n += 1
	return n
func _tag(animal:Dictionary,species:String,index:int,home:Vector2,longitude:float) -> void:
	animal.id = Fauna.make_id(world_seed,world_cell,species,index)
	animal.get("ring",animal.body).set_meta("animal_id",animal.id)
	animal.species = species
	animal.clock_offset = (longitude-Geo.CLOCK_LONGITUDE)/15.+sin(float(animal.phase))*.20
	animal.habitat_label = HABITATS.get(habitat(home),"此地")
	animal.activity = ""

# Follow a dry, walkable line towards a freshwater cell and stop on the last bank.
func _water_access(home:Vector2,pools:Array[Vector2]) -> Vector2:
	var nearest := Vector2.INF
	var reach := 125.
	for pool in pools:
		var d := home.distance_to(pool)
		if d>reach: continue
		var last := home
		var steps := maxi(1,ceili(d/2.))
		for i in range(1,steps+1):
			var p := home.lerp(pool,float(i)/steps)
			if habitat(p)=="water":
				if not ground.fish_species_at(position.x+p.x,position.z+p.y).is_empty():
					nearest = last
					reach = d
				break
			if not available(p) or absf(height(p)-height(last))>1.: break
			last = p
	return nearest

func near_origin(a:Vector2,b:Vector2) -> bool:
	return a.length_squared() < b.length_squared()

func habitat(p:Vector2) -> String:
	return ground.habitat_at(position.x + p.x,position.z + p.y)

func height(p:Vector2) -> float:
	return ground.height_at(position.x + p.x,position.z + p.y)

func available(p:Vector2) -> bool:
	return absf(p.x) < 254 and absf(p.y) < 254 and (settlement == null or not settlement.occupied(position.x+p.x,position.z+p.y))

func plant_patch(centre:Vector2,biome:String,cover:Dictionary) -> void:
	var trees := 0
	var pine_chance := 0.07
	match biome:
		"woodland":
			trees = random.randi_range(3,9)
			pine_chance = 0.22
		"plain":
			trees = random.randi_range(1,5) if random.randf() < 0.34 else 0
		"shore":
			trees = random.randi_range(1,3)
			pine_chance = 0.0
	for i in trees:
		var p := centre + Vector2(random.randfn(0,9),random.randfn(0,9))
		if not available(p) or habitat(p) != biome:
			continue
		var pine := random.randf() < pine_chance
		var size := random.randf_range(4.3,8.2)
		var pose := at_ground(p,size)
		if biome == "shore":
			pose.basis = pose.basis.scaled_local(Vector3(1.15,0.92,1.15))
		cover["pines" if pine else "trees"].append(pose)
	var barren := biome in ["arid","highland"]
	var litter := random.randi_range(5,15)
	if biome == "steppe": litter *= 2
	for i in litter:
		var point := centre + Vector2(random.randfn(0,8),random.randfn(0,8))
		if not available(point) or habitat(point) != biome:
			continue
		var kind := "grass"
		var size := random.randf_range(0.74,1.64)
		if biome == "shore" and i % 3 != 0:
			kind = "reeds"
		elif (barren and i % 3 != 0) or i == 1:
			kind = "rock"
		elif i % 7 == 0 and biome not in ["highland","steppe"]:
			kind = "shrubs"
			size = random.randf_range(0.65,1.6)
		elif not barren and i % 4 == 1:
			kind = "flowers"
		if kind == "reeds":
			size = random.randf_range(0.75,1.25)
		cover[kind].append(at_ground(point,size))

func at_ground(p:Vector2,size:float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,random.randf()*TAU).scaled_local(Vector3(size*random.randf_range(0.84,1.17),size,size)),
		Vector3(p.x,height(p),p.y))

func scatter(key:String, material:Material, transforms:Array, parent:Node3D, near_range:float, far_range:float) -> void:
	if transforms.is_empty():
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = shapes[key]
	instances.instance_count = transforms.size()
	for i in transforms.size():
		instances.set_instance_transform(i,transforms[i])
	var group := MultiMeshInstance3D.new()
	group.multimesh = instances
	group.material_override = material
	if key=="blossom": group.name="Blossoms"
	group.visibility_range_begin = near_range
	group.visibility_range_end = far_range
	if key in ["flowers","grass","near_tussock","sward","middle_grass","blossom","reeds","far_pine","far_leaf","contact"]:
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(group)

func part(body:Node3D,key:String) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shapes[key]
	mesh.material_override = shapes.coat
	body.add_child(mesh)
	return mesh

func ground_route(p:Vector2, heading:Vector2) -> bool:
	var low := height(p)
	for i in range(-4,5):
		var point := p + heading * float(i)
		if not available(point) or not habitat(point) in ["woodland","plain","steppe"] or absf(height(point)-low)>2.0:
			return false
	return true

func make_herd(glades:Array[Vector2]) -> void:
	for glade in glades:
		var direction := Vector2.from_angle(random.randf()*TAU)
		for i in 3:
			var home := glade + Vector2(direction.y,-direction.x) * float(i-1) * 3.8
			if not ground_route(home,direction):
				continue
			var body := Node3D.new()
			add_child(body)
			var far := Node3D.new()
			body.add_child(far)
			part(far,"deer").material_override = shapes.spotted
			var head := part(far,"stag" if i == 0 else "doe")
			head.material_override = shapes.pelt
			head.position = Vector3(0.34,0.93,0)
			var legs: Array = []
			for hind in [false,true]:
				for side in [-1,1]:
					var leg := part(far,"hindleg" if hind else "foreleg")
					leg.material_override = shapes.pelt
					leg.position = Vector3(-0.43 if hind else 0.27,0.82,0.094*side)
					legs.append(leg)
			body.scale = Vector3.ONE * random.randf_range(0.76,1.1)
			herd.append({"body":body,"far":far,"stag":i==0,"head":head,"legs":legs,"home":home,"dir":direction,
				"phase":random.randf()*TAU,"alert":0.0,"retreat":1.0})
		if not herd.is_empty():
			return

func make_flock(banks:Array[Vector2]) -> void:
	for bank in banks:
		for i in 4:
			var roost := bank + Vector2(random.randf_range(-4,4),random.randf_range(-4,4))
			if not available(roost) or habitat(roost) != "shore":
				continue
			var bird := Node3D.new()
			add_child(bird)
			var far := Node3D.new()
			bird.add_child(far)
			part(far,"bird")
			part(far,"feet")
			var left := part(far,"left")
			var right := part(far,"right")
			var feeding := roost
			for side in 8:
				var candidate := roost + Vector2.from_angle((side+i)*TAU/8.) * 4.
				if available(candidate) and habitat(candidate) == "shore":
					feeding = candidate
					break
			birds.append({"body":bird,"far":far,"left":left,"right":right,"roost":roost,"feeding":feeding,
				"phase":random.randf_range(0.0,0.65) + i*0.28,"alert":0.0})
		if not birds.is_empty():
			return

# Only create a skeleton once the player can resolve its joints. The far
# silhouette and the skin share one transform, lifetime and notebook ID.
func near_subject(record:Dictionary, camera:Camera3D, distance:float) -> bool:
	var close := false
	if camera!=null:
		var cutoff := distance + (8. if not record.far.visible else 0.)
		close = camera.global_position.distance_squared_to(record.body.global_position)<cutoff*cutoff
	if close and not record.has("rig"):
		if record.has("stag"):
			var deer := Wildlife.WoodlandRig.new()
			record.body.add_child(deer)
			deer.build(false,record.stag,record.phase,record.body.scale.y<.82 and not record.stag)
			record.rig = deer
		else:
			var wader := Wildlife.Wader.new()
			record.body.add_child(wader)
			wader.build(record.phase)
			record.rig = wader
	if record.has("rig"):
		record.far.visible = not close
		record.rig.visible = close
	return close

func make_school(pools:Array[Vector2]) -> void:
	for pool in pools:
		for i in 4:
			var p := pool + Vector2(random.randf_range(-6,6),random.randf_range(-6,6))
			var direction := Vector2.from_angle(random.randf()*TAU)
			if habitat(p) != "water" or habitat(p + direction*0.9) != "water":
				continue
			var species: String = ground.fish_species_at(position.x+p.x,position.z+p.y)
			if species.is_empty():
				continue
			var body := Carp.new()
			add_child(body)
			body.build(species=="青海湖裸鲤")
			var ring := part(self,"ripple")
			ring.material_override = shapes.foam.duplicate()
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring.custom_aabb = AABB(Vector3(-1.5,-.05,-1.7),Vector3(3.9,.4,3.4))
			ring.rotation.y = -direction.angle()
			ring.position = Vector3(p.x,ground.water_height_at(position.x+p.x,position.z+p.y)+.012,p.y)
			fish.append({"body":body,"ring":ring,"species":species,"dir":direction,"phase":random.randf_range(0,14)})
		if not fish.is_empty():
			return

func close_grass() -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null: return
	var eye := to_local(camera.global_position)
	var p := Vector2(eye.x,eye.z)
	var near_tile := maxf(absf(p.x),absf(p.y)) < 292.0 and eye.y-height(p)<28.0
	var key := Vector2i((p/16.0).floor()) if near_tile else Vector2i(9999,9999)
	if key != grass_focus:
		grass_focus = key
		grass_queue.clear()
		for old:Vector2i in grass_cells.keys():
			if (old-key).length_squared()>8:
				if grass_cells[old] != null: grass_cells[old].queue_free()
				grass_cells.erase(old)
		if near_tile:
			for z in range(-2,3):
				for x in range(-2,3):
					var tile := key+Vector2i(x,z)
					if absi(tile.x*2+1)>31 or absi(tile.y*2+1)>31 or grass_cells.has(tile): continue
					grass_queue.append(tile)
			grass_queue.sort_custom(func(a:Vector2i,b:Vector2i): return a.distance_squared_to(key)<b.distance_squared_to(key))
	if grass_queue.is_empty(): return
	var tile:Vector2i = grass_queue.pop_front()
	var rng := RandomNumberGenerator.new()
	var absolute := world_cell*32 + tile
	rng.seed = hash(Vector3i(absolute.x,world_seed,absolute.y))
	var grass: Array = []
	var sward: Array = []
	var blooms: Array = []
	for i in 36:
		var tuft := Vector2(tile)*16.0 + Vector2(rng.randf_range(0.8,15.2),rng.randf_range(0.8,15.2))
		var biome := habitat(tuft)
		if biome == "water" or (biome in ["arid","highland"] and i%5!=0): continue
		for j in rng.randi_range(2,7):
			var at := tuft+Vector2(rng.randfn(0,0.59),rng.randfn(0,0.52))
			if not available(at) or (biome=="shore" and habitat(at)=="water"): continue
			var s := rng.randf_range(0.56,1.12)
			var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(s,s*rng.randf_range(0.70,1.18),s))
			grass.append(Transform3D(basis,Vector3(at.x,height(at),at.y)))
	# Lower, denser grasses between the taller tussocks. Sample the same ground
	# and plot exclusions as the other plants, with an independent detail pass.
	for i in 430:
		var at := Vector2(tile)*16. + Vector2(rng.randf(),rng.randf())*16.
		if not available(at): continue
		var biome := habitat(at)
		if biome in ["water","arid","highland"]: continue
		var s := rng.randf_range(.73,1.32)
		var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(s,s*rng.randf_range(.56,1.15),s))
		var pose := Transform3D(basis,Vector3(at.x,height(at),at.y))
		if beds.clear_at(at,.32*s): sward.append(pose)
		if biome in ["plain","woodland"] and i%21==0 and beds.clear_at(at,.70*s): blooms.append(pose)
	grass_cells[tile] = null
	if grass.is_empty() and sward.is_empty(): return
	var patch := Node3D.new()
	add_child(patch)
	scatter("near_tussock",reed_material,grass,patch,0,15)
	scatter("grass",grass_material,grass,patch,15,52)
	scatter("sward",reed_material,sward,patch,0,20)
	scatter("middle_grass",reed_material,sward,patch,20,31)
	scatter("blossom",reed_material,blooms,patch,0,29)
	if not blooms.is_empty(): patch.get_node("Blossoms").visible = flowers.visible
	grass_cells[tile] = patch

# The daily routine supplies a destination, never a per-frame teleport.
# On a fresh tile or a calendar skip, the encounter history is authoritative.
func advance_deer(animal:Dictionary, goal:Vector2, forward:float, dt:float, reset:bool) -> Vector2:
	var body:Node3D=animal.body
	var here:=Vector2(body.position.x,body.position.z)
	var alarm:bool=animal.alert>.01
	var rig=animal.get("rig")
	if reset or not animal.has("pace"):
		body.rotation.y=forward
		animal.pace=0.
		animal.hesitation=0.
		animal.alarmed=alarm
		if rig!=null: rig.steer(Vector3.ZERO,0.)
		return goal
	if dt<=0.: return here
	if alarm and not animal.alarmed:
		animal.hesitation=.13+.09*absf(sin(animal.phase))
		animal.pace=0.
	animal.alarmed=alarm
	animal.hesitation=maxf(0.,animal.hesitation-dt)
	var gap:=here.distance_to(goal)
	var travel:=here.direction_to(goal)
	var facing:=forward
	if gap>.012 and (alarm or gap>.065):
		facing=-travel.angle()
	elif alarm:
		facing=body.rotation.y
	var direction:=Vector3(cos(facing),0.,-sin(facing))
	if rig!=null and rig.visible:
		rig.steer(direction,dt,alarm)
	else:
		body.rotation.y=rotate_toward(body.rotation.y,facing,(7. if alarm else 2.35)*dt)
	var alignment:=smoothstep(.28,.95,body.basis.x.normalized().dot(Vector3(travel.x,0.,travel.y)))
	var accel:=11. if alarm else 2.1
	var limit:=5.1 if alarm else 1.6
	var desired:=minf(limit,sqrt(2.*accel*gap))
	animal.pace=move_toward(animal.pace,desired if animal.hesitation<=0. else 0.,accel*dt)
	return here.move_toward(goal,animal.pace*alignment*dt)

func present(dt:float, season_index:int, hour:float, weather:Dictionary, absolute_hour := -1.0, observer_present := true) -> void:
	var wind:Vector2 = weather.get("surface_wind",weather.get("wind",Vector2.ZERO))
	var season := clampi(weather.get("foliage_season",season_index),0,3)
	var snow := clampf(weather.get("snow",0.0),0.0,1.0)
	var damp := clampf(weather.get("wetness",0.0),0.0,1.0)
	var blade_water := float(weather.get("blade_water",0.))
	var key := Vector4i(season,roundi(snow*20),roundi(damp*20),roundi(blade_water*20))
	if wind!=last_wind:
		last_wind = wind
		for mat in [grass_material,flower_material,leaf_material,pine_material,reed_material,bark_material]:
			mat.set_shader_parameter("plant_wind",wind)
	if key != climate_key:
		climate_key = key
		deciduous.visible = season != 3
		flowers.visible = season<2
		for patch in grass_cells.values():
			if patch!=null and patch.has_node("Blossoms"):
				patch.get_node("Blossoms").visible = flowers.visible
		reed_material.set_shader_parameter("dormancy",preload("res://atlas/seasonal_climate.gd").GRASS_DORMANCY[season])
		leaf_material.set_shader_parameter("season_tint",LEAF_COLORS[season])
		for mat in [grass_material,flower_material]:
			mat.set_shader_parameter("tint",HERB_COLORS[season])
		for mat in [grass_material,flower_material,reed_material]:
			mat.set_shader_parameter("blade_water",blade_water)
		for mat in [grass_material,flower_material,rock_material,leaf_material,pine_material,reed_material,bark_material]:
			mat.set_shader_parameter("snow",snow)
		for mat in [grass_material,flower_material,rock_material,leaf_material,pine_material,reed_material,bark_material]:
			mat.set_shader_parameter("damp",damp)
	close_grass()
	var reset_motion := absf(last_world_hour-absolute_hour)>.25 or dt>.65
	last_world_hour = absolute_hour
	var persistent := fauna!=null and absolute_hour>=0.
	if persistent:
		# Re-entering a tile or loading the save at this instant yields the same pose.
		elapsed = fposmod(absolute_hour,24.*7.)*20.
	else:
		elapsed += dt
	var observer := Vector2.INF
	var local_eye := Vector3.INF
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	Populations.present(self,ground,specimens,elapsed,int(weather.get("term_index",season*6+3)),
		hour,float(weather.get("precip",0.0)),camera,available)
	if camera != null and observer_present:
		var eye := to_local(camera.global_position)
		local_eye = eye
		if maxf(absf(eye.x),absf(eye.z)) < 273.0 and absf(eye.y-height(Vector2(eye.x,eye.z)))<3.0:
			observer = Vector2(eye.x,eye.z)
	for animal in herd:
		var phase:float = animal.phase
		var step := elapsed * 0.095 + phase
		var run := cos(step)
		var dir:Vector2 = animal.dir
		var home:Vector2 = animal.home
		var local: float = fposmod(absolute_hour+float(animal.clock_offset),24.) if persistent else hour
		var water_trip := 0.
		var watering: Vector2 = animal.watering
		if watering.is_finite():
			water_trip = smoothstep(11.,11.3,local)*(1.-smoothstep(11.50,11.8,local))
			water_trip += smoothstep(20.5,20.8,local)*(1.-smoothstep(21.,21.3,local))
		var catchup := persistent and fauna.catching_up(animal.id,"鹿",absolute_hour,animal.clock_offset)
		if catchup: water_trip = 0.
		var base: Vector2 = home.lerp(watering,water_trip) if water_trip>0. else home
		var threatened := observer.distance_squared_to(base) < 13.*13.
		if threatened: animal.retreat = 1.0 if (home-observer).dot(dir)>0.0 else -1.0
		if persistent:
			if threatened: fauna.disturb(animal.id,"鹿",absolute_hour,animal.clock_offset,animal.retreat)
			animal.alert = fauna.alarm(animal.id,"鹿",absolute_hour)
			if animal.alert>0.: animal.retreat = fauna.encounters[animal.id].direction
		else:
			animal.alert = move_toward(animal.alert,1.0 if threatened else 0.0,dt*(0.73 if threatened else 0.15))
		var alert:float = animal.alert
		var retreat:float = animal.retreat
		var rest := 0. if catchup else Wildlife.bedding(local,0.)*(1.-alert)*(1.-water_trip)
		var feeding := (local>=4.5 and local<11.) or (local>=14.75 and local<20.5)
		# The endpoints are validated on dry, unoccupied terrain when the herd is placed.
		var spot := base.lerp(home + dir * lerpf(sin(step)*3.8*(1.-rest),retreat*4.0,alert),maxf(1.-water_trip,alert))
		var body:Node3D = animal.body
		var last := Vector2(body.position.x,body.position.z)
		var heading := -dir.angle() + PI * smoothstep(-0.18,0.18,-lerpf(run,retreat,alert))*(1.-rest)
		animal.head.rotation.z = lerpf(lerpf(-.85-.27*sin(elapsed*.66+phase),-.22,rest),.19,alert)
		if alert>.01: animal.activity = "抬头避让"
		elif water_trip>=.999: animal.activity = "到水边饮水"
		elif water_trip>.01: animal.activity = "沿草坡往返水边"
		elif rest>.7: animal.activity = "卧息反刍"
		elif catchup: animal.activity = "回草间补食"
		elif feeding: animal.activity = "在草间觅食"
		else:
			animal.activity = "在草坡缓行"
			animal.head.rotation.z = -.12
		if water_trip>.01 and alert<.01:
			var toward := home.direction_to(watering)
			heading = -toward.angle() + (PI if local>21. or (local>11.5 and local<20.) else 0.)
			animal.head.rotation.z = -.96 if water_trip>=.999 else -.12
		spot=advance_deer(animal,spot,heading,dt,reset_motion)
		body.position=Vector3(spot.x,height(spot)-.51*body.scale.y*rest,spot.y)
		var speed:=last.distance_to(spot)/dt if dt>0. and not reset_motion else 0.
		if alert>.01 and speed>1.4:animal.activity="受惊奔逃"
		if local_eye.distance_squared_to(body.position)<30.*30.:
			# Fit the hoof plane at inspection distance. The third sample also
			# follows cross-slopes when the herd is walking along a hillside.
			var forward := Vector2(cos(body.rotation.y),-sin(body.rotation.y))
			var side := Vector2(-forward.y,forward.x)
			var stride := .65*body.scale.x
			var width := .24*body.scale.z
			var fore := height(spot+forward*stride*.5)
			var aft := height(spot-forward*stride*.5)
			body.position.y = (fore+aft)*.5-.51*body.scale.y*rest
			body.rotation.z = clampf(atan2(fore-aft,stride),-.47,.47)
			body.rotation.x = clampf(-atan2(height(spot+side*width)-body.position.y,width),-.40,.40)
		else:
			body.rotation.z=0.
			body.rotation.x=0.
		if near_subject(animal,camera,88.):
			animal.rig.weather_coat(season,damp)
			var bite := float(water_trip>=.999 or ((feeding or catchup) and water_trip==0.))
			animal.rig.pose(elapsed,dt,speed,rest,bite*(1.-rest)*(1.-alert),alert,false,height)
			continue
		for i in 4:
			var stride := (1.0 if i in [0,3] else -1.0) * .29 * sin(elapsed*2.2+phase) * absf(run)*(1.-alert)
			animal.legs[i].rotation.z = lerpf(stride,1.18 if i<2 else -1.18,rest)
	for bird in birds:
		var f:float = elapsed*0.18 + bird.phase
		var roost:Vector2 = bird.roost
		var h: float = fposmod(absolute_hour+float(bird.clock_offset),24.) if persistent else fposmod(hour+sin(float(bird.phase))*.20,24.)
		var feed := smoothstep(6.,6.5,h)*(1.-smoothstep(11.,11.5,h)) + smoothstep(14.25,14.75,h)*(1.-smoothstep(18.5,19.,h))
		var extra := persistent and fauna.catching_up(bird.id,"水鸟",absolute_hour,bird.clock_offset)
		if extra: feed = 1.
		var bank := roost.lerp(bird.feeding,feed)
		var startled := observer.distance_squared_to(bank) < 10.0*10.0
		if persistent:
			if startled: fauna.disturb(bird.id,"水鸟",absolute_hour,bird.clock_offset,1.)
			bird.alert = fauna.alarm(bird.id,"水鸟",absolute_hour)
		else:
			bird.alert = move_toward(bird.alert,1.0 if startled else 0.0,dt*(1.1 if startled else 0.13))
		var airborne := maxf(sin(feed*PI),bird.alert)
		var spot := bank + Vector2(17*cos(f),11*sin(f)) * airborne
		var bird_body:Node3D = bird.body
		bird_body.position = Vector3(spot.x,height(spot) + 0.32 + airborne*(7.0 + 0.65*sin(f*2.0)),spot.y)
		bird_body.rotation.y = -atan2(11*cos(f),-17*sin(f))
		var foraging := feed > .99 and airborne < .1
		bird_body.rotation.z = -.42 * pow(maxf(0.,sin(3.*elapsed+bird.phase)),4.) if foraging else 0.
		if bird.alert > .3: bird.activity = "受惊飞起"
		elif airborne > .1: bird.activity = "在水岸盘飞"
		elif foraging: bird.activity = "落回浅岸补食" if extra else "沿浅岸啄食"
		else: bird.activity = "收翅歇在岸边"
		if near_subject(bird,camera,64.):
			bird_body.rotation.z = .06*airborne*sin(f*2.)
			bird.rig.pose(elapsed,dt,airborne,foraging,h<5. or h>20.)
			continue
		var folded := 1.-airborne
		bird.left.rotation.y = 1.28*folded
		bird.right.rotation.y = -1.28*folded
		bird.left.scale.z = lerpf(.45,1.,airborne)
		bird.right.scale.z = bird.left.scale.z
		var flap := lerpf(.09,0.12+sin(elapsed*6.1+bird.phase)*0.56,airborne)
		bird.left.rotation.x = -flap
		bird.right.rotation.x = flap
	for swimmer in fish:
		var h: float = fposmod(absolute_hour+float(swimmer.clock_offset),24.) if persistent else fposmod(hour,24.)
		var feeding := (h>=5. and h<9.) or (h>=17. and h<21.)
		if persistent and fauna.catching_up(swimmer.id,swimmer.species,absolute_hour,swimmer.clock_offset): feeding = true
		var deep := h<4. or h>=22.
		var period := (14. if feeding else 27.) * (2. if season == 3 else 1.)
		var beat := fmod(elapsed + float(swimmer.phase),period)
		var body:Carp = swimmer.body
		var ring:MeshInstance3D = swimmer.ring
		if ring.has_meta("observation_wait"):
			var wait := maxf(0.,float(ring.get_meta("observation_wait"))-dt)
			beat = fposmod(12.-wait+.33,4.)
			if wait > 0.:
				ring.set_meta("observation_wait",wait)
			else:
				ring.remove_meta("observation_wait")
		var disturbed := false
		if persistent:
			if observer.distance_squared_to(Vector2(ring.position.x,ring.position.z))<6.*6.:
				fauna.disturb(swimmer.id,swimmer.species,absolute_hour,swimmer.clock_offset,1.)
			disturbed = fauna.alarm(swimmer.id,swimmer.species,absolute_hour)>0.
			deep = deep or disturbed
		body.visible = not deep and beat < 1.0
		ring.visible = not deep and beat < 3.0
		body.swim(ring.position,swimmer.dir,beat,period,swimmer.phase,deep)
		swimmer.activity = "破水翻身" if body.visible else ("涟漪未散" if ring.visible else "潜在水下")
		if disturbed: swimmer.activity = "受惊潜入深水"
		if ring.visible:
			ring.material_override.set_shader_parameter("beat",beat)
