extends Node3D

const Botany = preload("res://atlas/botany.gd")
const CountryBotany = preload("res://atlas/country_botany.gd")
const Populations = preload("res://atlas/field_populations.gd")
const Chapters = preload("res://atlas/ecosystem_chapters.gd")
const EcologySim = preload("res://atlas/ecosystem_sim.gd")
const Geography = preload("res://atlas/planet_geography.gd")
const METRES_PER_DEGREE := 111195.08
const TILE := 160.0
const POLAR_ROW := ceili(180.0*METRES_PER_DEGREE/TILE)-1

static var shapes := {}
static var geography:RefCounted
var materials := {}
var chunks := {}
var fauna := {}
var ecology = EcologySim.new()
var ecology_site_id := ""
var pending: Array[Vector2i] = []
var last_cell := Vector2i(-1,-1)
var last_anchor := Vector2.INF
var last_conditions := Vector4i(-1,-1,-1,-1)
var last_wind := Vector2.INF

func prepare() -> void:
	if shapes.is_empty():
		var broad := CountryBotany.broadleaf(383,false)
		var pine := Botany.new().tree(true,941)
		shapes = {"bark":broad[0], "crown":broad[1], "pine_bark":pine[0], "pine":pine[1],
			"far_crown":CountryBotany.broadleaf(383,true)[1], "far_pine":Botany.new().distant_tree(true),
			"limbs":Botany.new().distant_boughs(), "grass":CountryBotany.grass_tussock()}
	if not materials.is_empty(): return
	var canopy := ShaderMaterial.new()
	canopy.shader = preload("res://atlas/country_canopy.gdshader")
	canopy.set_shader_parameter("needles",preload("res://atlas/surfaces/spruce_bough.png"))
	canopy.set_shader_parameter("broadleaf",preload("res://atlas/surfaces/oak_leaves.png"))
	var pine:ShaderMaterial = canopy.duplicate()
	pine.set_shader_parameter("season_tint",Color("#647c62"))
	var bark := ShaderMaterial.new()
	bark.shader = preload("res://atlas/local_bark.gdshader")
	bark.set_shader_parameter("bark_map",preload("res://luoyang/bark_willow_Diffuse.jpg"))
	var herbs := ShaderMaterial.new()
	herbs.shader = preload("res://atlas/country_grass.gdshader")
	materials = {"crown":canopy,"pine":pine,"bark":bark,"grass":herbs}

# Fixed latitude strips and periodic longitude cells keep the same plants
# rooted at the same coordinates after a local tangent frame gets recentered.
static func latitude_for(row: int, fraction: float) -> float:
	return (row + fraction) * TILE / METRES_PER_DEGREE - 90.0

static func columns(row: int) -> int:
	return maxi(1,roundi(360.0 * METRES_PER_DEGREE * cos(deg_to_rad(latitude_for(row,0.5))) / TILE))

static func column(longitude: float, count: int) -> int:
	return floori(fposmod(longitude + 180.0,360.0) / 360.0 * count)

func clear_chunks() -> void:
	for chunk:Node3D in chunks.values(): chunk.queue_free()
	chunks.clear()
	fauna.clear()
	ecology_site_id = ""
	ecology.reset({}, 0)
	pending.clear()
	last_cell = Vector2i(-1,-1)

func update_view(land, focus: Vector2, view_radius: float, terrain_seed: int, season: int, weather: Dictionary) -> void:
	var map:Vector2 = land.to_map(focus)
	var latitude := 34.0 - map.y / 2.4
	if view_radius > 1900.0:
		if not chunks.is_empty() or not pending.is_empty(): clear_chunks()
		return
	if last_anchor != land.anchor:
		for key:Vector2i in chunks:
			var center:Vector2=land.from_map(chunk_map(key))
			chunks[key].position=Vector3(center.x,0.,center.y)
		last_anchor = land.anchor
	prepare()
	var longitude := 103.0 + map.x / 2.8
	var row := clampi(floori((latitude + 90.0) * METRES_PER_DEGREE / TILE),0,POLAR_ROW)
	var cell := Vector2i(column(longitude,columns(row)),row)
	if cell != last_cell:
		last_cell = cell
		var wanted := {}
		pending.clear()
		# Near rings fill first; each call constructs at most one new patch.
		for ring in 3:
			for dy in range(-ring,ring+1):
				if row+dy<0 or row+dy>POLAR_ROW: continue
				var count := columns(row+dy)
				var base_column := column(longitude,count)
				for dx in range(-ring,ring+1):
					if maxi(absi(dx),absi(dy))!=ring: continue
					var key := Vector2i(posmod(base_column+dx,count),row+dy)
					wanted[key] = true
					if not chunks.has(key): pending.append(key)
		for key in chunks.keys():
			if not wanted.has(key):
				chunks[key].queue_free()
				chunks.erase(key)
				fauna.erase(key)
	update_conditions(latitude,season,weather)
	if not pending.is_empty():
		var key:Vector2i = pending.pop_front()
		var chunk := make_chunk(land,key,terrain_seed)
		add_child(chunk)
		chunks[key] = chunk

func in_chunk(point:Vector2) -> bool:
	return absf(point.x)<TILE*.49 and absf(point.y)<TILE*.49

func place_fauna(land, chunk:Node3D, key:Vector2i, seed_value:int) -> void:
	if geography == null: geography = Geography.new()
	var centre := Vector2(chunk.position.x,chunk.position.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value,key,"global fauna"])
	var records: Array[Dictionary] = []
	var used := {}
	var chapter_here := Chapters.site_near(
		Vector2(wrapf(103.+land.to_map(centre).x/2.8,-180.,180.),34.-land.to_map(centre).y/2.4), 3.0)
	var budget := 4 if not chapter_here.is_empty() else 2
	# Walk the chapter food-web from a chunk-dependent offset so later species appear.
	var chapter_cursor := absi(key.x + key.y * 3) if not chapter_here.is_empty() else 0
	for offset:Vector2 in [Vector2.ZERO,Vector2(-38,-38),Vector2(38,38),Vector2(38,-38),Vector2(-38,38)]:
		if used.size()>=budget: break
		var point := centre+offset
		var map:Vector2 = land.to_map(point)
		var lonlat := Vector2(wrapf(103.+map.x/2.8,-180.,180.),34.-map.y/2.4)
		var geo:Dictionary = geography.describe(lonlat,0.)
		var biome := Populations.habitat(land,point)
		var region:String = geo.region.get_slice(" · ",0)
		if (biome=="sea")==geo.land: continue
		var pool := Populations.global_pool(region,geo.island,lonlat,biome)
		for id in used: pool.erase(id)
		if pool.is_empty(): continue
		var id:String
		if chapter_here.is_empty():
			id = pool[rng.randi_range(0,pool.size()-1)]
		else:
			id = pool[chapter_cursor % pool.size()]
			chapter_cursor += 1
		var group := Populations.place(chunk,land,id,offset,biome,rng,in_chunk)
		if not group.is_empty():
			used[id] = true
			records.append_array(group)
	if not records.is_empty(): fauna[key] = records

func present_fauna(land, elapsed:float, term:int, hour:float, rain:float, camera:Camera3D, dt:float = 1.0 / 60.0) -> void:
	for key in fauna:
		Populations.present(chunks[key],land,fauna[key],elapsed,term,hour,rain,camera,in_chunk)
	_tick_ecology(land, term, hour, dt)

func _tick_ecology(land, term:int, hour:float, dt:float) -> void:
	if fauna.is_empty():
		return
	var records: Array = []
	var site := {}
	for key in fauna:
		records.append_array(fauna[key])
		if site.is_empty() and chunks.has(key):
			var centre := Vector2(chunks[key].position.x, chunks[key].position.z)
			var map: Vector2 = land.to_map(centre)
			site = Chapters.site_near(
				Vector2(wrapf(103.+map.x/2.8,-180.,180.), 34.-map.y/2.4), 3.0)
	if site.is_empty():
		if ecology_site_id != "":
			ecology_site_id = ""
			ecology.reset({}, 0)
		return
	var site_id := str(site.get("id", ""))
	if site_id != ecology_site_id:
		ecology_site_id = site_id
		ecology.reset(site, hash(site_id))
	ecology.tick(records, hour, term, dt)

func observation_extra(kind: String) -> String:
	if ecology_site_id == "" or ecology.chapter.is_empty():
		return ""
	return ecology.observation_extra(kind)

func update_conditions(latitude: float, season: int, weather: Dictionary) -> void:
	var wind:Vector2 = weather.get("surface_wind",weather.get("wind",Vector2.ZERO))
	wind = wind.snappedf(.35)
	if wind!=last_wind:
		last_wind = wind
		for mat:ShaderMaterial in [materials.crown,materials.pine,materials.grass,materials.bark]:
			mat.set_shader_parameter("plant_wind",wind)
	var local_season := 1 if absf(latitude)<24.0 else season
	var key := Vector4i(local_season,roundi(10.0*float(weather.get("snow",0.0))),
		roundi(10.0*float(weather.get("wetness",0.0))),int(absf(latitude)<24.0))
	if key == last_conditions: return
	last_conditions = key
	var foliage := [Color("#88965d"),Color("#718753"),Color("#a18c54"),Color("#817c61")]
	materials.crown.set_shader_parameter("season_tint",Color("#538355") if key.w==1 else foliage[local_season])
	materials.grass.set_shader_parameter("tint",Color("#7c895c") if local_season<2 else Color("#948963"))
	for mat: ShaderMaterial in [materials.crown,materials.pine,materials.grass,materials.bark]:
		mat.set_shader_parameter("snow",key.y*0.1)
		mat.set_shader_parameter("damp",key.z*0.1)

static func chunk_map(key:Vector2i)->Vector2:
	var longitude:=(key.x+.5)*360./columns(key.y)-180.
	return Vector2((longitude-103.)*2.8,(34.-latitude_for(key.y,.5))*2.4)

func make_chunk(land, key: Vector2i, terrain_seed: int) -> Node3D:
	var chunk := Node3D.new()
	var count := columns(key.y)
	var latitude := latitude_for(key.y,.5)
	var map := chunk_map(key)
	var centre:Vector2 = land.from_map(map)
	chunk.position = Vector3(centre.x,0.0,centre.y)
	place_fauna(land,chunk,key,terrain_seed)
	var base:float = land.base_height(map)
	var profile:Color = land.cover_at(map,base,0.0)
	# Each patch spans only 160 m. An ice field or a deep seabed needs no meshes.
	if base < -120.0 or profile.a > .85 or absf(latitude)>73.: return chunk
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x,terrain_seed,key.y))
	var broad: Array[Transform3D] = []
	var pines: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	for z in 12:
		for x in 12:
			var uv := (Vector2(x,z)+Vector2(rng.randf(),rng.randf()))/12.0
			var geo := Vector2(((key.x+uv.x)*360.0/count-283.0)*2.8,(34.0-latitude_for(key.y,uv.y))*2.4)
			var point:Vector2 = land.from_map(geo)
			var elevation:float = land.base_height(geo)
			var noise_pos := (Vector2(key) + uv) * TILE
			var noise:float = land.noise.get_noise_2d(noise_pos.x,noise_pos.y)
			var cover:Color = land.cover_at(geo,elevation,noise)
			if cover.a<.32 or cover.a>.74: continue
			var at := Vector3(point.x-centre.x,land.height_at(point.x,point.y),point.y-centre.y)
			if rng.randf() < smoothstep(.30,.82,cover.r)*(1.-cover.b)*(1.-cover.g):
				var pine := rng.randf() < smoothstep(35.,64.,absf(latitude)+elevation/125.0)
				var size := rng.randf_range(4.8,10.3) * lerpf(.65,1.45,cover.r)
				var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3.ONE*size)
				(pines if pine else broad).append(Transform3D(basis,at))
			var herbs := (1.0 - cover.g) * (1.0-cover.b) * (1.0-cover.r*.42)
			if rng.randf() < herbs:
				for i in 6:
					var shift := Vector2(rng.randfn(0.,1.35),rng.randfn(0.,1.35))
					var spot := point+shift
					if land.is_marine(spot.x,spot.y): continue
					var h:float = land.height_at(spot.x,spot.y)
					var scale_factor := rng.randf_range(.7,1.65)
					var grass_basis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3.ONE*scale_factor)
					grass.append(Transform3D(grass_basis,Vector3(at.x+shift.x,h,at.z+shift.y)))
	scatter(chunk,broad,"bark","bark",0,145)
	scatter(chunk,broad,"limbs","bark",145,1100)
	scatter(chunk,broad,"crown","crown",0,145)
	scatter(chunk,broad,"far_crown","crown",145,2600)
	scatter(chunk,pines,"pine_bark","bark",0,450)
	scatter(chunk,pines,"pine","pine",0,145)
	scatter(chunk,pines,"far_pine","pine",145,2600)
	scatter(chunk,grass,"grass","grass",0,175)
	return chunk

func scatter(chunk: Node3D, poses: Array[Transform3D], shape: String, material: String, near_m: float, far_m: float) -> void:
	if poses.is_empty(): return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = shapes[shape]
	multi.instance_count = poses.size()
	for i in poses.size(): multi.set_instance_transform(i,poses[i])
	var group := MultiMeshInstance3D.new()
	group.name = shape
	group.multimesh = multi
	group.material_override = materials[material]
	group.visibility_range_begin = near_m
	group.visibility_range_end = far_m
	if near_m > 0.0 or shape == "grass": group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(group)
