extends Node3D

const Preferences = preload("res://atlas/map_preferences.gd")
const Geo = preload("res://atlas/map_geography.gd")

const Crop := preload("res://atlas/field_crop.gd")
var farm: Dictionary = Crop.DEFAULT.duplicate()
const Field = preload("res://atlas/field_observations.gd")

signal observation_requested(subject: Dictionary)
signal closed
signal visit_requested(index:int)
signal advance_requested
signal season_requested
signal nature_requested
signal pause_requested

const Land = preload("res://atlas/country_land.gd")
const Settlements = preload("res://atlas/country_settlement.gd")
const Scenery = preload("res://atlas/disaster_scenery.gd")
var hazards := Scenery.new()
const Ecology = preload("res://atlas/country_ecology.gd")
const Life = preload("res://atlas/country_life.gd")
const Places = preload("res://atlas/country_places.gd")
const HABITATS = preload("res://atlas/habitat_atlas.gd").LABELS
const CELL := 512.
var land = Land.new()
var places = Places.new()
var transport := preload("res://atlas/country_roads.gd").new()
var world_hour := 10.
signal field_work_requested(cell: Vector2i, index: int)
var rural
var farm_book := preload("res://atlas/country_farm_book.gd").new()
var farm_button := Button.new()
var actions := HBoxContainer.new()
var season_day := 0
var farm_hour := -1
var farm_season := -1
var fauna := preload("res://atlas/country_fauna.gd").new()
var camera := Camera3D.new()
var atmosphere := Environment.new()
var sun := DirectionalLight3D.new()
var controls := CanvasLayer.new()
var scale_bar = preload("res://atlas/scale_bar.gd").new()
var status := Label.new()
var help := Label.new()
var enter_button := Button.new()
var village_button := Button.new()
var wildlife_button := Button.new()
var foot_button := Button.new()
var pause_button := Button.new()
var target := Vector2.ZERO
var center := Vector2.ZERO
var radius := 1000.
var view_radius := 1000.
var exit_radius := 100000.
var heading := 0.
var elevation := .75
var on_foot := false
var seed_value := 190
var tiles := {}
var pending:Array[Vector2i] = []
var last_cell := Vector2i(20000000,20000000)
var detail_active := false
var city_list:Array = []
var nearby := -1
var last_season := 0
var weather:Dictionary = {}
var hud_timer := 0.
var active := true
var boat := MeshInstance3D.new()
var sailing := false
var walking_into_town := false
var zooming_into_town := false
var rain := CPUParticles3D.new()
var drop_material := ShaderMaterial.new()
var last_sky := -1
var observed:WeakRef
var subject_height := .3
var click_origin := Vector2.INF

func build(relief, map_point:Vector2, map_distance:float, yaw:float, pitch:float, seed_number:int, font:Font, cities:Array) -> void:
	seed_value = seed_number
	city_list = cities
	add_child(land)
	land.setup(relief,map_point,seed_value)
	target = land.from_map(map_point)
	center = target
	heading = yaw
	elevation = pitch
	radius = maxf(4.,map_distance*land.scale_m.x)
	exit_radius = 5.4*land.scale_m.x
	view_radius = radius
	add_child(transport)
	add_child(places)
	places.build(land,relief,font,cities)
	var sky := Sky.new()
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = preload("res://atlas/surfaces/day_sky.hdr")
	sky.sky_material = panorama
	atmosphere.sky = sky
	atmosphere.background_mode = Environment.BG_SKY
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#d8e0e5")
	atmosphere.fog_enabled = true
	atmosphere.fog_sky_affect = .16
	sun.rotation_degrees = Vector3(-45,-35,0)
	sun.directional_shadow_max_distance = 170.
	add_child(sun)
	camera.fov = 54.
	add_child(camera)
	camera.current = true
	boat.hide()
	add_child(boat)
	build_weather()
	build_ui(font)
	move_camera()
	land.refresh(center,view_radius)
	places.update_view(center,view_radius)

func build_ui(font:Font) -> void:
	add_child(controls)
	controls.add_child(scale_bar)
	scale_bar.font = font
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#172d2def")
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: style.set_content_margin(side,9)
	panel.add_theme_stylebox_override("panel",style)
	panel.position = Vector2(14,12)
	panel.theme = Theme.new()
	panel.theme.default_font = font
	panel.theme.default_font_size = Preferences.font_size - 1
	controls.add_child(panel)
	var rows := VBoxContainer.new()
	panel.add_child(rows)
	rows.add_child(status)
	var bar := HBoxContainer.new()
	rows.add_child(bar)
	add_button(bar,foot_button,"走到地面",toggle_foot)
	add_button(bar,village_button,"到村口",find_household)
	add_button(bar,wildlife_button,"观察野物",watch_wildlife)
	add_button(bar,enter_button,"进入聚落",enter_place)
	add_button(bar,Button.new(),"山川手记",nature_requested.emit)
	add_button(bar,pause_button,"暂停推演",pause_requested.emit)
	add_button(bar,Button.new(),"推演 8 小时",advance_requested.emit)
	add_button(bar,Button.new(),"换季",season_requested.emit)
	add_button(bar,Button.new(),"返回舆图",closed.emit)
	var field_row := HBoxContainer.new()
	rows.add_child(field_row)
	rows.add_child(actions)
	add_button(actions,farm_button,"本庄田簿",show_farm_book)
	farm_button.hide()
	rows.add_child(farm_book)
	farm_book.build(self)
	farm_book.work_requested.connect(field_work_requested.emit)
	field_row.add_child(Field.make_menu(observation_subjects, inspect_observation, observation_focus))
	field_row.add_child(help)
	help.modulate = Color("#c2d4c5")
	help.add_theme_font_size_override("font_size",13)
	update_help()

func add_button(bar:Container,button:Button,title:String,action:Callable) -> void:
	button.text = title
	button.pressed.connect(action)
	bar.add_child(button)

func update_help() -> void:
	help.text = "%s %s · %s 加快 · 右键环视 · 滚轮后退俯瞰" % [Preferences.movement_hint(), "行舟" if sailing else "行走", Preferences.key_name("run")] if on_foot else "滚轮缩放 · 双击地表定位 · 左键平移 · 右键环视 · %s 移动" % Preferences.movement_hint()
	help.text += " · 近处可点鸟兽或鱼纹"
	foot_button.text = "回到俯瞰" if on_foot else ("登舟观水" if land.habitat_at(target.x,target.y)=="water" else "走到地面")
	scale_bar.visible = not on_foot

func toggle_foot() -> void:
	transport.followed = ""
	observed=null
	subject_height=.3
	if on_foot:
		on_foot = false
		sailing = false
		boat.hide()
		elevation = .55
		radius = 48.
	else:
		var place_index:int = places.nearest(target)
		if places.distance_to_place(target,place_index)<160.:
			walking_into_town = true
			visit_requested.emit(place_index)
			walking_into_town = false
			return
		# An aerial focus can land on a roof. Start the walker outside its walls.
		var tile = tiles.get(tile_at(target))
		if tile!=null and tile[0].blocks_walker(target.x,target.y):
			var road:Vector3 = tile[0].anchors.get("road",Vector3.INF)
			if road.is_finite(): target=Vector2(road.x,road.z)
		center = target
		on_foot = true
		sailing = land.habitat_at(target.x,target.y)=="water" and not transport.along_road(target)
		if sailing:
			if not boat.mesh: build_boat()
			boat.show()
		elevation = -.07
		radius = 2.
		view_radius = radius
	move_camera()
	update_help()

func enter_place() -> void:
	var index:int = places.nearest(target)
	if index >= 0 and places.distance_to_place(target,index) <= 5000.:
		visit_requested.emit(index)

func find_household() -> void:
	var best := INF
	var closest := Vector2.ZERO
	for tile in tiles.values():
		var anchors:Dictionary = tile[0].anchors
		if anchors.is_empty(): continue
		var road := Vector2(anchors.road.x,anchors.road.z)
		var dist := road.distance_to(target)
		if dist < best:
			closest = road
			best = dist
	if best == INF: return
	look_at_site(closest,30.,-.85,.23)
	if rural!=null: register_farmstead(nearest_farmstead())

func watch_wildlife() -> void:
	var best := INF
	var subject:Node3D
	var distance := 10.
	for tile in tiles.values():
		var eco = tile[1]
		for group in [eco.herd,eco.birds,eco.fish]:
			for individual: Dictionary in group:
				var animal_node:Node3D = individual.get("ring",individual.body)
				if not animal_node.is_visible_in_tree(): continue
				var animal:Vector3 = animal_node.global_position
				var d := target.distance_squared_to(Vector2(animal.x,animal.z))
				if d < best:
					best = d
					subject = animal_node
					distance = 7. if individual.has("ring") else 10.
	if subject:
		var p:=subject.global_position
		look_at_site(Vector2(p.x,p.z),distance,-.65,.22)
		observed=weakref(subject)

func observation_focus() -> Vector3:
	return Vector3(target.x, land.height_at(target.x, target.y), target.y)

func resume_wildlife(id: String) -> void:
	var parts := id.split("/")
	var key: Vector2i = Vector2i(parts[2].to_int(),parts[3].to_int())-land.grid_offset
	if not tiles.has(key) and key in pending:
		pending.erase(key)
		pending.push_front(key)
		update_tiles()
		var geo: Vector2 = land.to_map(center)
		var local_hour := Geo.local_hour(world_hour,Geo.longitude(geo.x))
		tiles[key][1].present(0.,last_season,local_hour,weather,world_hour,active)
	if not tiles.has(key): return
	var eco = tiles[key][1]
	for group: Array in [eco.herd,eco.birds,eco.fish]:
		for animal: Dictionary in group:
			if animal.id == id:
				observed = weakref(animal.get("ring",animal.body))
				return

func tile_place(eco) -> String:
	var geo: Vector2 = land.to_map(Vector2(eco.position.x, eco.position.z))
	return "郊野 · 东经 %.3f° 北纬 %.3f°" % [103.0 + geo.x / 2.8, 34.0 - geo.y / 2.4]

func field_prefix(eco) -> String:
	return "country/%d/%d/%d" % [seed_value, eco.world_cell.x, eco.world_cell.y]

func tile_animals(eco, prefix: String, place: String) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	for group: Array in [eco.herd,eco.birds,eco.fish]:
		for i in group.size():
			var animal: Dictionary = group[i]
			if not animal.get("ring",animal.body).is_visible_in_tree(): continue
			var rec := Field.specimen(prefix,"animal",animal.species,i,place,animal.activity,animal.body.global_position)
			if eco.last_world_hour>=0.:
				rec.life_events = fauna.life_events(animal,eco.last_world_hour)
			records.append(rec)
	return records

func revisit_animal(id: String) -> bool:
	var key := tile_at(center)
	if not tiles.has(key): return false
	var eco = tiles[key][1]
	var subject := Field.match_subject(tile_animals(eco,field_prefix(eco),tile_place(eco)),id)
	if subject.is_empty(): return false
	inspect_observation(subject)
	return true

func tile_people(life, prefix: String, place: String) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	var roles := ["农人", "摊主", "乡人", "车夫", "更夫"]
	for i in life.people.size():
		var person: Dictionary = life.people[i]
		var actor: Node3D = person.actor
		if not actor.is_visible_in_tree(): continue
		var role: String = roles[person.get("job",i)]
		var record := Field.specimen(prefix, "person", role, i, place, person.activity, actor.global_position)
		record.name = "%s · %s" % [person.household_name,person.worker_name] if person.has("worker_name") else "村道%s · %d号" % [role,i+1]
		records.append(record)
	return records

func observation_subjects() -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	var focus := observation_focus()
	for tile in tiles.values():
		var eco = tile[1]
		var prefix := field_prefix(eco)
		var place := tile_place(eco)
		records.append_array(tile_animals(eco, prefix, place))
		records.append_array(tile_people(tile[2], prefix, place))
		var settlement = tile[0]
		if settlement.has_meta("farm_cell"):
			for index in settlement.parcels.size():
				var parcel: Dictionary = settlement.parcels[index]
				if not parcel.has("inventory"): continue
				var plot_prefix := prefix+"/plot"+str(index)
				for r in parcel.inventory.nearby_plants(focus,eco.position,plot_prefix,place,last_season):
					r.plot_index = index
					Crop.annotate(r,parcel.state)
					records.append(r)
		for record in eco.field_plants.nearby_plants(focus,eco.position,prefix,place,weather.get("foliage_season",last_season),true):
			if record.species in ["粟","稻"]: Crop.annotate(record,field_state_at(tile[0],Field.position_of(record)))
			records.append(record)
	return records

func inspect_observation(subject: Dictionary) -> void:
	var point := Field.position_of(subject)
	if subject.kind != "plant":
		# People can go off shift and animals can move while the menu is open.
		var current := {}
		for tile in tiles.values():
			var eco = tile[1]
			var prefix := field_prefix(eco)
			if not str(subject.id).begins_with(prefix + "/"): continue
			var place := tile_place(eco)
			var candidates := tile_people(tile[2], prefix, place) if subject.kind == "person" else tile_animals(eco, prefix, place)
			current = Field.match_subject(candidates, subject.id)
			break
		if current.is_empty(): return
		subject = current
		point = Field.position_of(subject)
	else:
		subject.activity = Field.plant_state(subject.species, weather.get("foliage_season",last_season))
		var tile = tiles.get(tile_at(Vector2(point.x, point.z)))
		var inventory = tile[1].field_plants if tile!=null else null
		if subject.has("plot_index"):
			if tile==null or subject.plot_index<0 or subject.plot_index>=tile[0].parcels.size(): return
			inventory = tile[0].parcels[subject.plot_index].get("inventory")
		if subject.species in ["粟","稻"]:
			if inventory==null or not inventory.plants.has(subject.species): return
			var state := field_state_at(tile[0],point)
			if state.stage in ["fallow","stubble"] or state.crop!=subject.species: return
			Crop.annotate(subject,state)
		if inventory != null:
			subject.plant_neighbour = inventory.neighbour_note(subject.species, subject.index)
	var geo: Vector2 = land.to_map(Vector2(point.x, point.z))
	var biome: String = land.habitat_at(point.x, point.z)
	subject.place = "%s · 东经 %.3f° 北纬 %.3f°" % [HABITATS[biome], 103.0 + geo.x / 2.8, 34.0 - geo.y / 2.4]
	var tree: bool = subject.species in ["阔叶树","松树","柳树","樟树","榕树"]
	look_at_site(Vector2(point.x, point.z), 18.0 if tree else 7.0, -.65, .22)
	subject_height = maxf(.4, point.y - land.height_at(point.x, point.z) + (3.2 if tree else .5))
	view_radius = radius
	move_camera()
	observation_requested.emit(subject)

func look_at_site(spot:Vector2,range_m:float,yaw:float,pitch:float) -> void:
	transport.followed = ""
	observed=null
	subject_height=1.3
	target = spot
	center = target
	on_foot = false
	sailing = false
	boat.hide()
	radius = range_m
	heading = yaw
	elevation = pitch
	update_help()

func build_boat() -> void:
	var b = preload("res://atlas/local_mesh_builder.gd").new()
	var timber := Color("#705439")
	for j in 8:
		var u := float(j)/8.
		var v := float(j+1)/8.
		var w := .14+.66*sin(u*PI)
		var w2 := .14+.66*sin(v*PI)
		var rise := .3*pow(absf(u*2.-1.),2)
		var rise2 := .3*pow(absf(v*2.-1.),2)
		var z := u*4.9-2.45
		var z2 := v*4.9-2.45
		for side:float in [-1.,1.]:
			var a := Vector3(side*w,rise+.33,z)
			var c := Vector3(side*w2,rise2+.33,z2)
			var foot := Vector3(side*w*.63,-.11,z)
			var end := Vector3(side*w2*.63,-.11,z2)
			b.tri(a,c,end,timber)
			b.tri(a,end,foot,timber)
			b.tube(a,c,.037,.037,timber.lightened(.18),6)
		b.tri(Vector3(-w*.63,-.10,z),Vector3(w*.63,-.10,z),Vector3(w2*.63,-.10,z2),timber)
		b.tri(Vector3(-w*.63,-.10,z),Vector3(w2*.63,-.10,z2),Vector3(-w2*.63,-.10,z2),timber)
	for z:float in [-1.15,.85]:
		b.tube(Vector3(-.66,.19,z),Vector3(.66,.19,z),.11,.11,timber.lightened(.12),4)
	boat.mesh = b.finish()
	var wood := StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo = true
	wood.vertex_color_is_srgb = true
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	boat.material_override = wood

func build_weather() -> void:
	drop_material.shader = preload("res://atlas/precipitation.gdshader")
	var drop := QuadMesh.new()
	drop.material = drop_material
	rain.mesh = drop
	rain.amount = 480
	rain.lifetime = 2.
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(8,2,8)
	rain.local_coords = false
	rain.emitting = false
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)

func update_rain(local:Dictionary) -> void:
	var snowy:bool = local.kind==4
	if last_sky!=local.kind:
		last_sky = local.kind
		rain.mesh.size = Vector2(.034,.034) if snowy else Vector2(.018,.24)
		rain.gravity = Vector3(0,-1.5 if snowy else -12.,0)
		rain.initial_velocity_min = .8 if snowy else 6.
		rain.initial_velocity_max = 1.6 if snowy else 9.
		drop_material.set_shader_parameter("snow",snowy)
		rain.restart()
	rain.emitting = (snowy or local.kind==2) and view_radius<180.
	if rain.emitting:
		rain.position = camera.position-camera.global_basis.z*4.+Vector3.UP*5.
		rain.direction = Vector3(local.wind.x*.055,-1.,local.wind.y*.055).normalized()
		drop_material.set_shader_parameter("aggregate",local.get("snow_aggregate",0.))
		drop_material.set_shader_parameter("opacity",clampf(.23+local.precip*.5,.23,.7))

func set_farm(value: Dictionary) -> void:
	var next := Crop.state(value)
	if next == farm: return
	farm = next
	Crop.set_material(land.ground,farm)
	for tile in tiles.values(): _apply_farm(tile)

func field_state_at(settlement, point: Vector3) -> Dictionary:
	for parcel: Dictionary in settlement.parcels:
		var local := Vector2(point.x-settlement.position.x,point.z-settlement.position.z)
		if Rect2(parcel.center-parcel.size*.5,parcel.size).has_point(local): return parcel.state
	return farm

func nearest_farmstead() -> Array:
	var best := INF
	var found := []
	for tile: Array in tiles.values():
		var road: Vector3 = tile[0].anchors.get("road",Vector3.INF)
		if not road.is_finite() or tile[0].parcels.is_empty() or tile[0].houses.is_empty(): continue
		var distance_sq := target.distance_squared_to(Vector2(road.x,road.z))
		if distance_sq<best:
			best = distance_sq
			found = tile
	return found

func register_farmstead(tile: Array) -> Dictionary:
	if rural==null or tile.is_empty(): return {}
	var settlement = tile[0]
	if settlement.has_meta("farm_cell"): return rural.sites[settlement.get_meta("farm_cell")]
	if settlement.anchors.is_empty() or settlement.houses.is_empty() or settlement.parcels.is_empty(): return {}
	var key: Vector2i = tile_at(Vector2(settlement.position.x,settlement.position.z))+land.grid_offset
	var geo: Vector2 = land.to_map(Vector2(settlement.position.x,settlement.position.z))
	var site: Dictionary = rural.visit_site(key,land.relief.metres_at(geo.x,geo.y),settlement.houses.size(),settlement.parcels.size(),floori(world_hour))
	if site.book.plot_count(site.place)!=settlement.parcels.size(): return {}
	settlement.set_meta("farm_cell",key)
	tile[2].bind_farm(site.book,site.place,settlement)
	var junction: Dictionary = settlement.market_junction
	if transport.rural_haul!=null and not junction.is_empty():
		site.pickup = junction.pickup
		transport.rural_haul.register(site,junction.geo,junction.route,junction.share,junction.access_metres)
	_refresh_parcels(tile,site)
	return site

func _refresh_parcels(tile: Array, site: Dictionary) -> void:
	var settlement = tile[0]
	for i in settlement.parcels.size():
		var f: Dictionary = site.book.plot_view(site.place,i)
		settlement.set_plot_farm(i,f)
		var parcel: Dictionary = settlement.parcels[i]
		if not parcel.has("inventory"): parcel.inventory = Field.new()
		Crop.register(parcel.inventory,parcel.points,parcel.state)
	tile[1].field_plants.plants.erase("粟")
	tile[1].field_plants.plants.erase("稻")
	tile[2].sync_farm(world_hour)

func show_farm_book() -> void:
	var tile := nearest_farmstead()
	if not tile.is_empty(): farm_book.open(register_farmstead(tile))

func _apply_farm(tile: Array) -> void:
	if tile[0].has_meta("farm_cell"): return
	tile[0].set_farm(farm)
	Crop.register(tile[1].field_plants,tile[0].field_crops,farm)
	tile[2].farm_activity = Crop.work(farm)
	tile[2].farm_stage = farm.stage

func set_hazards(events: Array, hour: int = -1) -> void:
	hazards.quake_onset(events,hour)
	if hazards.update(events, land.ground, true):
		for tile in tiles.values(): update_field_hazards(tile[0])

func update_field_hazards(settlement) -> void:
	if settlement.field_crops.is_empty(): return
	var stalk: Vector3 = settlement.field_crops[settlement.field_crops.size() / 2]
	var field: Vector3 = settlement.position + stalk
	var geo: Vector2 = land.to_map(Vector2(field.x,field.z))
	var locusts := hazards.strength("locust",geo)
	settlement.material.set_shader_parameter("crop_loss",maxf(locusts,hazards.strength("pests",geo)))
	settlement.material.set_shader_parameter("drought",hazards.strength("drought",geo))
	settlement.material.set_shader_parameter("leaf_pests",hazards.strength("pests",geo))
	Scenery.swarm(settlement,stalk,locusts,land.seed_for_cell(tile_at(Vector2(field.x,field.z))))

func tile_at(point:Vector2) -> Vector2i:
	return Vector2i((point/CELL).round())

func update_tiles() -> void:
	var show_detail := view_radius < 3800.
	var cell := tile_at(center)
	if cell != last_cell or detail_active != show_detail:
		last_cell = cell
		detail_active = show_detail
		pending.clear()
		for key:Vector2i in tiles.keys():
			if not show_detail or (key-cell).abs().x>2 or (key-cell).abs().y>2:
				for layer in tiles[key]: layer.queue_free()
				tiles.erase(key)
		if show_detail:
			for dz in range(-2,3):
				for dx in range(-2,3):
					var next := cell+Vector2i(dx,dz)
					if not tiles.has(next): pending.append(next)
			pending.sort_custom(func(a:Vector2i,b:Vector2i): return a.distance_squared_to(cell)<b.distance_squared_to(cell))
	if pending.is_empty(): return
	var key := pending.pop_front() as Vector2i
	var settlement = Settlements.new()
	var ecology = Ecology.new()
	var life = Life.new()
	for layer in [settlement,ecology,life]:
		layer.position = Vector3(key.x*CELL,0,key.y*CELL)
		add_child(layer)
	var tile_center := Vector2(key)*CELL
	var place_index:int = places.nearest(tile_center)
	var place_position = places.coordinates[place_index] if place_index>=0 else null
	settlement.regional_roads = transport if transport.book else null
	settlement.build(land,key,seed_value,place_position)
	ecology.fauna = fauna
	ecology.build(land,key,seed_value,settlement)
	for step: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT]:
		if tiles.has(key+step):
			var neighbour = tiles[key+step][0]
			settlement.join_lane(neighbour,step.x>0)
			neighbour.join_lane(settlement,step.x<0)
	life.build(land,key,seed_value,settlement)
	tiles[key] = [settlement,ecology,life]
	_apply_farm(tiles[key])
	if rural!=null and (rural.sites.has(key+land.grid_offset) or (active and target.distance_to(tile_center)<480. and view_radius<650.)):
		register_farmstead(tiles[key])
	if not hazards.reports.is_empty(): update_field_hazards(settlement)
	if not weather.is_empty():
		settlement.set_conditions(last_season,weather.wetness,weather.snow)

func move_target(dest:Vector2) -> void:
	transport.followed = ""
	observed=null
	subject_height=.3
	var geo:Vector2 = land.to_map(dest)
	var bounded := geo.clamp(Vector2(-83.95,-47.95),Vector2(83.95,47.95))
	if bounded != geo: dest=land.from_map(bounded)
	if on_foot:
		var tile = tiles.get(tile_at(dest))
		if tile != null and tile[0].blocks_walker(dest.x,dest.y): return
		var water: bool = land.habitat_at(dest.x,dest.y) == "water"
		if water != sailing and (sailing or not transport.along_road(dest)): return
	target = dest
	if on_foot and not sailing:
		var index:int = places.nearest(dest)
		if places.distance_to_place(dest,index)<115. and places.distance_to_place(center,index)>=115.:
			walking_into_town = true
			visit_requested.emit(index)
			walking_into_town = false

func move_camera() -> void:
	var aim := Vector3(center.x,land.height_at(center.x,center.y)+subject_height,center.y)
	var back := Vector3(sin(heading),0,cos(heading))
	camera.near = clampf(view_radius*.00006,.07,75.)
	camera.far = maxf(12000.,view_radius*9.)
	if on_foot:
		if not sailing and transport.along_road(center): aim.y = maxf(aim.y,transport.surface_y(center)+subject_height)
		camera.position = aim+Vector3.UP*1.38
		camera.look_at(camera.position-back*cos(elevation)+Vector3.UP*sin(elevation))
		if sailing:
			boat.position = aim-Vector3.UP*.3
			boat.rotation.y = heading
	else:
		camera.position = aim+(back*cos(elevation)+Vector3.UP*sin(elevation))*view_radius
		camera.position.y = maxf(camera.position.y,land.height_at(camera.position.x,camera.position.z)+1.68)
		camera.look_at(aim)
		scale_bar.measure(camera,aim,Vector2.ONE)

func surface_hit(pixel:Vector2) -> Variant:
	var origin := camera.project_ray_origin(pixel)
	var ray := camera.project_ray_normal(pixel)
	var dist := 1.
	var previous := 0.
	while dist < camera.far:
		var p := origin+ray*dist
		if p.y <= land.height_at(p.x,p.z):
			for step in 12:
				var mid := (previous+dist)*.5
				p = origin+ray*mid
				if p.y > land.height_at(p.x,p.z): previous=mid
				else: dist=mid
			p = origin+ray*dist
			return Vector2(p.x,p.z)
		previous = dist
		dist = dist*1.45+1.
	return null

func zoom(inward:bool, pixel:Vector2) -> void:
	if on_foot:
		if not inward: toggle_foot()
		return
	if inward:
		if radius < 1200.:
			var index:int = places.nearest(target)
			if index>=0 and places.distance_to_place(target,index)<300.:
				zooming_into_town = true
				visit_requested.emit(index)
				zooming_into_town = false
				return
		if radius <= 4.1:
			toggle_foot()
			return
		if pixel.distance_to(get_viewport().get_visible_rect().size*.5)>8.:
			var hit = surface_hit(pixel)
			if hit != null and center.distance_to(hit)<view_radius*2.: move_target(target.lerp(hit,.23))
		radius = maxf(4.,radius*.74)
	else:
		radius /= .74
		if radius >= exit_radius: closed.emit()

func _unhandled_input(event:InputEvent) -> void:
	if not active or not is_visible_in_tree(): return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			click_origin = Vector2.INF if event.double_click else event.position
		elif event.position.distance_to(click_origin) <= 5.0:
			click_origin = Vector2.INF
			var animals: Array[Dictionary] = []
			var eye := Vector2(camera.position.x,camera.position.z)
			for tile in tiles.values():
				var eco = tile[1]
				var offset := (Vector2(eco.position.x,eco.position.z) - eye).abs()
				if maxf(offset.x,offset.y) <= CELL*.5 + 65.0:
					animals.append_array(tile_animals(eco, field_prefix(eco), tile_place(eco)))
			var subject := Field.pick_animal(camera, event.position, animals, land)
			if not subject.is_empty():
				get_viewport().set_input_as_handled()
				inspect_observation(subject)
			return
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		if on_foot: toggle_foot()
		else: closed.emit()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		heading -= event.relative.x*.005
		elevation = clampf(elevation+event.relative.y*(-.004 if on_foot else .004),-1.25 if on_foot else .12,1.48)
	elif event is InputEventMouseMotion and not on_foot and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		move_target(target+Vector2(-event.relative.x,-event.relative.y).rotated(-heading)*view_radius*.0014)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom(event.button_index==MOUSE_BUTTON_WHEEL_UP,event.position)
		elif event.button_index==MOUSE_BUTTON_LEFT and event.double_click and not on_foot:
			var picked:int = places.pick(camera,event.position)
			if picked>=0: visit_requested.emit(picked)
			else:
				var hit = surface_hit(event.position)
				if hit!=null: move_target(hit)
		else: return
	else: return
	if is_inside_tree(): get_viewport().set_input_as_handled()

func present(dt:float, local:Dictionary, season:int, hour:float, running:bool, sky_name:String) -> void:
	weather = local
	hazards.tremor(camera,dt)
	last_season = season
	var motion := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	motion += Preferences.movement()
	if motion.length_squared()>.01:
		var speed := (4.2 if Preferences.pressed("run") else 1.65) if on_foot else maxf(5.,radius*.65)
		move_target(target+motion.normalized().rotated(-heading)*dt*speed)
	var weight := 1.-exp(-12.*dt*Preferences.response)
	if observed:
		var animal=observed.get_ref()
		if is_instance_valid(animal) and animal.is_inside_tree():
			var pos:Vector3=animal.global_position
			target=Vector2(pos.x,pos.z)
			subject_height=maxf(.3,pos.y-land.height_at(pos.x,pos.z)+.55)
		else:
			observed=null
			subject_height=.3
	var road_target = transport.follow_position(world_hour)
	if road_target != null:
		target = road_target
	center = target if on_foot or road_target != null else center.lerp(target,weight)
	view_radius = lerpf(view_radius,radius,weight)
	move_camera()
	land.refresh(center,view_radius)
	land.set_conditions(season,local)
	update_rain(local)
	update_tiles()
	if transport.book:
		transport.material_override.set_shader_parameter("wet",local.wetness)
		transport.material_override.set_shader_parameter("snow",local.snow)
		transport.refresh(center,view_radius,world_hour)
	places.update_view(center,view_radius)
	var hourly := farm_hour!=floori(world_hour) or farm_season!=season
	farm_hour = floori(world_hour)
	farm_season = season
	for tile in tiles.values():
		if tile[0].has_meta("farm_cell"):
			if hourly: _refresh_parcels(tile,rural.sites[tile[0].get_meta("farm_cell")])
			else: tile[2].sync_farm(world_hour)
		tile[1].present(dt,season,hour,local,world_hour,active)
		tile[2].present(dt,season,hour,local)
	var daylight := smoothstep(-.18,.28,cos((hour-12.)*TAU/24.))
	sun.shadow_enabled = view_radius < 450.
	sun.light_energy = lerpf(.11,1.04-local.cloud*.32,daylight)
	sun.light_color = Color("#9db1d0").lerp(Color("#fff0d4"),daylight)
	sun.rotation_degrees = Vector3(-maxf(11.,54.*sin(clampf((hour-6.)/12.,0.,1.)*PI)),30.-(hour-6.)*12.,0.)
	atmosphere.background_energy_multiplier = lerpf(.09,.87,daylight)
	atmosphere.ambient_light_energy = lerpf(.27,.65,daylight)
	atmosphere.fog_light_color = Color("#344659").lerp(Color("#c3cdcb"),daylight)
	atmosphere.fog_sky_affect = .16 + .75*smoothstep(.55,.98,local.cloud)
	atmosphere.fog_density = (.000013+.0003*local.fog+.00032*local.precip)/maxf(1.,view_radius/1800.)
	hud_timer -= dt
	if hud_timer<=0.:
		hud_timer = .25
		var geo:Vector2 = land.to_map(center)
		var biome:String = land.habitat_at(center.x,center.y)
		var place_name: String = HABITATS[biome]
		if biome in ["water","shore"]:
			var river := preload("res://atlas/natural_world.gd").river_at(geo, land.hydro_at(geo, land.base_height(geo)))
			if not river.is_empty(): place_name = river + " · " + place_name
		var local_season := preload("res://atlas/seasonal_climate.gd").calendar_caption(["春","夏","秋","冬"][season],local)
		status.text = "%s　　东经 %.3f°　北纬 %.3f°　　%s · 地方时 %02d 时 · %s　%d°C" % [place_name,103.+geo.x/2.8,34.-geo.y/2.4,local_season,floori(hour),sky_name,roundi(local.temp)]
		if not transport.followed.is_empty(): status.text += "　"+transport.caption
		if on_foot: status.text += "　·　视高 1.68 米"
		status.text += hazards.report_caption
		update_help()
		nearby = places.nearest(center)
		enter_button.visible = nearby>=0 and places.distance_to_place(center,nearby)<=5000.
		if enter_button.visible: enter_button.text = "进入"+str(city_list[nearby][0])
		village_button.visible = false
		wildlife_button.visible = false
		for tile in tiles.values():
			tile[0].set_conditions(season,local.wetness,local.snow)
			if not tile[0].anchors.is_empty(): village_button.visible = true
			var eco = tile[1]
			if not eco.herd.is_empty() or not eco.birds.is_empty() or not eco.fish.is_empty(): wildlife_button.visible = true
		var near_farm := nearest_farmstead() if rural!=null else []
		farm_button.visible = not near_farm.is_empty()
		if farm_button.visible and view_radius<400. and not near_farm[0].has_meta("farm_cell"):
			var road: Vector3 = near_farm[0].anchors.road
			if target.distance_to(Vector2(road.x,road.z))<240.: register_farmstead(near_farm)
		if farm_book.visible:
			if tiles.has(farm_book.current.cell-land.grid_offset): farm_book.refresh()
			else: farm_book.hide()
		pause_button.text = "暂停推演" if running else "继续推演"
