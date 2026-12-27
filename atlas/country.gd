extends Node3D

const Preferences = preload("res://atlas/map_preferences.gd")
const Geo = preload("res://atlas/map_geography.gd")

const Crop := preload("res://atlas/field_crop.gd")
var farm: Dictionary = Crop.DEFAULT.duplicate()
const Field = preload("res://atlas/field_observations.gd")

signal observation_requested(subject: Dictionary)
signal closed
signal crossed_atlas_border(map_location:Vector2)
signal rebase_requested
signal visit_requested(index:int)
signal advance_requested
signal season_requested
signal term_requested(index:int)
const Almanac = preload("res://atlas/almanac.gd")
signal nature_requested
signal pause_requested

const Land = preload("res://atlas/country_land.gd")
const Settlements = preload("res://atlas/country_settlement.gd")
const Scenery = preload("res://atlas/disaster_scenery.gd")
var hazards := Scenery.new()
const Ecology = preload("res://atlas/country_ecology.gd")
const FieldSpecies = preload("res://atlas/field_species.gd")
const Ecosystem = preload("res://atlas/ecosystem_chapters.gd")
const WorldWeather = preload("res://atlas/world_weather.gd")
const Constellations = preload("res://atlas/constellation_view.gd")
const Life = preload("res://atlas/country_life.gd")
const Places = preload("res://atlas/country_places.gd")
const MapCamera = preload("res://atlas/map_camera.gd")
const WalkerBody = preload("res://atlas/walker_body.gd")
const StreetAudio = preload("res://atlas/street_audio.gd")
const RoadView = preload("res://atlas/country_routes.gd")
const FlightWeather = preload("res://atlas/flight_weather.gd")
const HABITATS = preload("res://atlas/habitat_atlas.gd").LABELS
const CELL := 512.
const UNLOADED_TILE := Vector2i(20000000,20000000)
const TILE_BUILD_BUDGET_USEC := 4200
const DIVE_FINISH_HEIGHT := 2.08
var land = Land.new()
var places = Places.new()
var place_font:Font
var road_view = RoadView.new()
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
var tracks:=preload("res://atlas/meadow_tracks.gd").new()
var fauna := preload("res://atlas/country_fauna.gd").new()
var camera := Camera3D.new()
var atmosphere := Environment.new()
var sun := DirectionalLight3D.new()
var controls := CanvasLayer.new()
var scale_bar = preload("res://atlas/scale_bar.gd").new()
var status := Label.new()
var weather_details := Label.new()
var chart := Constellations.new()
var weather_elapsed := 0.
var help := Label.new()
var enter_button := Button.new()
var village_button := Button.new()
var wildlife_button := Button.new()
var foot_button := Button.new()
var dive_button := Button.new()
var pause_button := Button.new()
var target := Vector2.ZERO
var center := Vector2.ZERO
var radius := 1000.
var view_radius := 1000.
var exit_radius := 100000.
var heading := 0.
var elevation := .75
var on_foot := false
var third_person := false
var walker_body: Node3D
var walker_was := Vector2.INF
var street_audio: Node
var person_button := Button.new()
const FOLLOW_DISTANCE := 3.08
var seed_value := 190
var tiles := {}
var previous_tiles := {}
var pending:Array[Vector2i] = []
var last_cell := UNLOADED_TILE
var building_cell := UNLOADED_TILE
var building_settlement: Settlements
var building_ecology: Ecology
var tile_steps:Array[Callable] = []
var detail_active := false
var synchronous_tile := false
var first_tile_update := true
var city_list:Array = []
var nearby := -1
var last_season := 0
var weather:Dictionary = {}
var hud_timer := 0.
var active := true
var boat := MeshInstance3D.new()
var sailing := false
var effects = preload("res://atlas/ground_weather.gd").new()
var flight_weather := FlightWeather.new()
var rain:CPUParticles3D = effects.rain
var observed:WeakRef
var observed_kind := ""
var observed_population := 0
var subject_height := .3
var inspection_height := MapCamera.EYE_HEIGHT
var view_inspection_height := MapCamera.EYE_HEIGHT
var flight_elevation := .55
var camera_from := Transform3D.IDENTITY
var camera_blend := 0.
var overhead_view := false
var connects_to_globe := false
var globe_alignment := 0.
var exit_pending := false
var foot_entry_pending := false
var queued_close_height := MapCamera.EYE_HEIGHT
var rebase_pending := false
var diving := false
var dive_height := 0.
var dive_elapsed := 0.
var dive_pitch := .54
var dive_start_pitch := .54
var click_origin := Vector2.INF

func build(relief, map_point:Vector2, map_distance:float, yaw:float, pitch:float, seed_number:int, font:Font, cities:Array, radius_metres:float=0.) -> void:
	seed_value = seed_number
	city_list = cities
	place_font = font
	add_child(land)
	land.setup(relief,map_point,seed_value)
	target = land.from_map(map_point)
	center = target
	heading = yaw
	elevation = pitch
	radius = radius_metres if radius_metres>0. else maxf(4.,map_distance*land.scale_m.x)
	exit_radius = 5.4*land.scale_m.x
	view_radius = radius
	globe_alignment = globe_alignment_target()
	add_child(transport)
	add_child(places)
	places.build(land,relief,font,cities)
	add_child(road_view)
	Almanac.install_sky(atmosphere,true)
	atmosphere.sky.sky_material.set_shader_parameter("layered_clouds",true)
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		sun.light_angular_distance=.52
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	atmosphere.ambient_light_sky_contribution = .38
	atmosphere.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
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
	walker_body = WalkerBody.new()
	add_child(walker_body)
	walker_body.build()
	walker_body.bind_ground(walker_surface)
	walker_body.hide()
	effects.rng.seed = seed_number+311
	add_child(effects)
	street_audio = StreetAudio.new()
	add_child(street_audio)
	add_child(flight_weather)
	build_ui(font)
	move_camera()
	land.refresh(center,view_radius)
	places.update_view(center,view_radius,not diving)

func build_ui(font:Font) -> void:
	add_child(controls)
	controls.add_child(chart)
	chart.setup(camera,font,select_sky)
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
	var weather_row := HBoxContainer.new()
	rows.add_child(weather_row)
	weather_row.add_child(weather_details)
	var weather_audio := CheckButton.new()
	effects.connect_toggle(weather_audio)
	weather_row.add_child(weather_audio)
	weather_details.add_theme_font_size_override("font_size",13)
	weather_details.modulate = Color("#d2e2dc")
	var bar := HBoxContainer.new()
	rows.add_child(bar)
	add_button(bar,foot_button,"走到地面",toggle_foot)
	add_button(bar,person_button,"第三人称",toggle_third_person)
	add_button(bar,dive_button,"俯冲",toggle_dive)
	dive_button.tooltip_text="沿镜头当前瞄准的地表下降，依次经过实际云层和降水区"
	add_button(bar,village_button,"到村口",find_household)
	add_button(bar,wildlife_button,"观察生物",watch_wildlife)
	add_button(bar,enter_button,"进入聚落",enter_place)
	add_button(bar,Button.new(),"山川手记",nature_requested.emit)
	add_button(bar,pause_button,"暂停推演",pause_requested.emit)
	add_button(bar,Button.new(),"推演 8 小时",advance_requested.emit)
	bar.add_child(chart.selector)
	bar.add_child(Almanac.menu(term_requested.emit,season_requested.emit))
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
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.x = 470.
	update_help()

func add_button(bar:Container,button:Button,title:String,action:Callable) -> void:
	button.text = title
	button.pressed.connect(action)
	bar.add_child(button)

func update_help() -> void:
	help.text = "滚轮近看地表 · 左键平移 · {walk} 移动 · 右键转向" if inspection_height<MapCamera.EYE_HEIGHT else (
		"{walk} %s · {run} 加快 · 右键环视 · 滚轮向前近看、向后升空" % ("行舟" if sailing else "行走") if on_foot else
		"滚轮缩放 · 双击地表定位 · 左键平移 · 右键环视 · {walk} 移动")
	if on_foot and not sailing and inspection_height>=MapCamera.EYE_HEIGHT:
		help.text += " · T 切换回第一人称" if third_person else " · T 第三人称"
	help.text = help.text.format({"walk":Preferences.movement_hint(),"run":Preferences.key_name("run")}) + " · 近处可点鸟兽或鱼纹"
	foot_button.text = "回到俯瞰" if on_foot else ("登舟观水" if land.habitat_at(target.x,target.y)=="water" and not is_finite(bridge_height(target)) else "走到地面")
	scale_bar.visible = chart.mode==0 and (not on_foot or inspection_height<MapCamera.EYE_HEIGHT)
	if observed != null:
		var entry:Array = FieldSpecies.ENTRIES[observed_kind]
		var population := ""
		if observed_population>0:
			var fish:bool = observed_kind=="fish" or FieldSpecies.Fauna.ANIMALS.get(observed_kind,{}).get("form") in ["fish","shrimp"]
			population = "　·　%s %d %s" % ["眼前族群" if observed_population>1 else "独行",observed_population,"尾" if fish else "只"]
		var term := int(weather.get("term_index", last_season*6+3))
		var map:Vector2 = land.to_map(target)
		var lonlat := Vector2(wrapf(103.+map.x/2.8,-180.,180.),34.-map.y/2.4)
		var site:Dictionary = Ecosystem.site_near(lonlat, 3.0)
		var note := Ecosystem.observation_lines(observed_kind, term, site)
		help.text = "%s%s\n%s" % [entry[0],population,entry[1]]
		if note != "":
			help.text += "\n"+note
	wildlife_button.text = "观察下一种" if observed != null else "观察生物"
	dive_button.visible=diving or (not on_foot and view_radius>15.)
	dive_button.text="停止俯冲" if diving else "俯冲"
	if diving: help.text="俯冲中 · %s · 滚轮或 Esc 接管"%flight_weather.phase(camera.position.y)
	if chart.mode>0: help.text = chart.caption()

func select_sky(mode:int) -> void:
	if mode>0: stop_dive()
	move_camera()
	update_help()

func toggle_third_person() -> void:
	third_person = not third_person
	person_button.text = "第一人称" if third_person else "第三人称"
	if walker_body!=null: walker_body.visible = third_person and on_foot and not sailing
	move_camera()
	update_help()

func toggle_foot(through_wheel:bool=false) -> void:
	stop_dive()
	var previous := camera.transform
	if not through_wheel: chart.set_mode(0)
	transport.followed = ""
	observed=null
	subject_height=.3
	inspection_height=MapCamera.EYE_HEIGHT
	view_inspection_height=inspection_height
	foot_entry_pending=false
	queued_close_height=MapCamera.EYE_HEIGHT
	exit_pending=false
	if on_foot:
		on_foot = false
		sailing = false
		boat.hide()
		if walker_body!=null: walker_body.hide()
		elevation = flight_elevation if through_wheel else .55
		radius = 4. if through_wheel else 48.
	else:
		# Wheel descent ends at the surface actually under the camera. A distant
		# pan destination or a building's predefined road anchor can be far away.
		if through_wheel: target=center
		center=target
		on_foot = true
		sailing = land.habitat_at(target.x,target.y)=="water" and not is_finite(bridge_height(target)) and not transport.along_road(target)
		if walker_body!=null: walker_body.visible=third_person and not sailing
		if sailing:
			if not boat.mesh: build_boat()
			boat.show()
		flight_elevation=clampf(asin(clampf(previous.basis.z.y,-1.,1.)),MapCamera.ORBIT_PITCH_MIN,MapCamera.ORBIT_PITCH_MAX) if chart.mode==0 else orbit_pitch()
		elevation = -.07
		radius = 2.
		view_radius = radius
	camera_from=previous
	camera_blend=1. if through_wheel else 0.
	move_camera()
	update_help()

func enter_place() -> void:
	var index:int = places.nearest(target)
	if index >= 0 and places.distance_to_place(target,index) <= 5000.:
		visit_requested.emit(index)

func find_household() -> void:
	var tile := household_for_visit()
	if tile.is_empty(): return
	var road:Vector3 = tile[0].anchors.road
	look_at_site(Vector2(road.x,road.z),30.,-.85,.23)
	if rural != null: register_farmstead(tile)

func household_for_visit() -> Array:
	var tile := nearest_farmstead()
	var previous_mode := synchronous_tile
	synchronous_tile = true
	while tile.is_empty() and (not pending.is_empty() or building_settlement != null):
		update_tiles()
		tile = nearest_farmstead()
	synchronous_tile = previous_mode
	return tile

func watch_wildlife() -> void:
	var candidates := {}
	collect_wildlife(candidates)
	if candidates.is_empty(): return
	var kinds := candidates.keys()
	kinds.sort()
	if observed != null and observed_kind in kinds:
		observed_kind = kinds[(kinds.find(observed_kind)+1)%kinds.size()]
	else:
		var best := INF
		for kind in kinds:
			var d:float = candidates[kind][1]
			if candidates[kind][5]: d -= 18.*18.
			if d < best:
				best = d
				observed_kind = kind
	var entry:Array = FieldSpecies.ENTRIES[observed_kind]
	var subject:Node3D = candidates[observed_kind][0]
	observed_population = candidates[observed_kind][2]
	var spread:float = candidates[observed_kind][3]
	if observed_kind == "fish":
		for swimmer in candidates[observed_kind][4]:
			swimmer.ring.set_meta("observation_wait",12.)
	var p := subject.global_position
	if subject.has_meta("animal_id"):
		var distance := 1.23 if observed_kind=="fish" else (4.1 if observed_kind=="deer" else 2.4)
		look_at_site(Vector2(p.x,p.z),distance,subject.rotation.y+.12 if observed_kind=="fish" else -.65,.22)
	else:
		look_at_site(Vector2(p.x,p.z),maxf(entry[2],spread*2.6),subject.rotation.y+.32,.27)
	observed = weakref(subject)
	subject_height = p.y-land.height_at(p.x,p.z)+float(entry[3])
	view_radius = radius
	move_camera()
	update_help()

func collect_wildlife(candidates:Dictionary) -> void:
	for tile in tiles.values():
		var eco = tile[1]
		add_specimens(candidates,eco.specimens)
		for kind in ["deer","wader","fish"]:
			var group:Array = eco.herd if kind=="deer" else (eco.birds if kind=="wader" else eco.fish)
			if group.is_empty(): continue
			var subject:Node3D = group[0].get("ring",group[0].body)
			for member in group:
				var candidate:Node3D = member.get("ring",member.body)
				if target.distance_squared_to(Vector2(candidate.global_position.x,candidate.global_position.z)) < target.distance_squared_to(Vector2(subject.global_position.x,subject.global_position.z)):
					subject = candidate
			var spread := 0.
			for member in group:
				var node:Node3D = member.get("ring",member.body)
				spread = maxf(spread,node.position.distance_to(subject.position)*.5)
			add_candidate(candidates,kind,subject,group.size(),spread,group if kind=="fish" else [])

func add_specimens(candidates:Dictionary,specimens:Array[Dictionary]) -> void:
	for specimen in specimens:
		if specimen.get("dead", false) or not specimen.body.visible:
			continue
		var living := 0
		for peer in specimens:
			if peer.id == specimen.id and not peer.get("dead", false) and peer.body.visible:
				living += 1
		add_candidate(candidates,specimen.id,specimen.body,living if living>0 else specimen.population,specimen.spread)

func add_candidate(candidates:Dictionary,kind:String,subject:Node3D,population:int,spread:float,school:Array=[]) -> void:
	var p := subject.global_position
	var d := target.distance_squared_to(Vector2(p.x,p.z))
	# On foot, a nearby animal already reacting to this observer takes the first focus.
	var encountered := on_foot and d <= 18.*18. and subject.has_meta("animal_id") and fauna.encounters.has(subject.get_meta("animal_id"))
	var previous: Array = candidates.get(kind,[])
	if previous.is_empty() or (encountered and not previous[5]) or (encountered == previous[5] and d < previous[1]):
		candidates[kind] = [subject,d,population,spread,school,encountered]

func has_wildlife() -> bool:
	for tile in tiles.values():
		var eco = tile[1]
		if not eco.herd.is_empty() or not eco.birds.is_empty() or not eco.fish.is_empty(): return true
		for specimen in eco.specimens:
			if specimen.body.visible: return true
	return false

func observation_focus() -> Vector3:
	return Vector3(target.x, land.height_at(target.x, target.y), target.y)

func resume_wildlife(id: String) -> void:
	var parts := id.split("/")
	var key: Vector2i = Vector2i(parts[2].to_int(),parts[3].to_int())-land.grid_offset
	if not tiles.has(key) and (key in pending or key == building_cell):
		pending.erase(key)
		if key != building_cell: pending.push_front(key)
		synchronous_tile = true
		while not tiles.has(key) and (key in pending or key == building_cell): update_tiles()
		synchronous_tile = false
		if not tiles.has(key): return
		var geo: Vector2 = land.to_map(center)
		var local_hour := Geo.local_hour(world_hour,Geo.longitude(geo.x))
		tiles[key][1].present(0.,last_season,local_hour,weather,world_hour,active and on_foot)
	if not tiles.has(key): return
	var eco = tiles[key][1]
	for group: Array in [eco.herd,eco.birds,eco.fish]:
		for animal: Dictionary in group:
			if animal.id == id:
				observed_kind = "fish" if animal.has("ring") else ("wader" if animal.has("roost") else "deer")
				observed_population = group.size()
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
			if animal.has("breed"):
				rec.name="%s %d" % [eco.Cervids.LABEL[animal.breed],i+1]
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
	stop_dive()
	chart.set_mode(0)
	transport.followed = ""
	observed=null
	inspection_height=MapCamera.EYE_HEIGHT
	view_inspection_height=MapCamera.EYE_HEIGHT
	camera_blend=0.
	exit_pending=false
	foot_entry_pending=false
	queued_close_height=MapCamera.EYE_HEIGHT
	subject_height=1.3
	target = spot
	center = target
	on_foot = false
	sailing = false
	if walker_body!=null: walker_body.hide()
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
	var tile := household_for_visit()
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

func rebase(point:Vector2,routes:Array) -> void:
	var old_grid:Vector2i=land.grid_offset
	land.setup(land.relief,point,seed_value)
	var cells:Vector2i=land.grid_offset-old_grid
	var shift:=Vector2(cells)*CELL
	var offset:=Vector3(shift.x,0.,shift.y)
	target-=shift
	center-=shift
	camera_from.origin-=offset
	camera.position-=offset
	boat.position-=offset
	# Keep every visible patch in place while its local collision coordinates
	# and procedural detail are loaded in the new frame.
	for key:Vector2i in previous_tiles.keys(): release_previous_tile(key)
	for key:Vector2i in tiles:
		for layer:Node3D in tiles[key]: layer.position-=offset
		previous_tiles[key-cells]=tiles[key]
	tiles.clear()
	clear_tiles()
	places.hide()
	places.queue_free()
	places=Places.new()
	add_child(places)
	places.build(land,land.relief,place_font,city_list)
	road_view.hide()
	road_view.queue_free()
	road_view=RoadView.new()
	add_child(road_view)
	road_view.setup(land,places,routes)
	if transport.book:
		var old_transport = transport
		transport = preload("res://atlas/country_roads.gd").new()
		add_child(transport)
		transport.setup(land,old_transport.book,old_transport.layout)
		transport.rural_haul = old_transport.rural_haul
		if not old_transport.followed.is_empty(): transport.watch(old_transport.followed_route,old_transport.followed)
		old_transport.hide()
		old_transport.queue_free()
	first_tile_update=true
	rebase_pending=false

func release_previous_tile(key:Vector2i)->void:
	for layer:Node3D in previous_tiles[key]:
		layer.hide()
		layer.queue_free()
	previous_tiles.erase(key)

func clear_tiles() -> void:
	for key:Vector2i in tiles.keys(): remove_tile(key)
	discard_tile_build()
	pending.clear()
	last_cell = UNLOADED_TILE
	detail_active = false

func remove_tile(key:Vector2i) -> void:
	for layer:Node3D in tiles[key]:
		layer.hide()
		layer.queue_free()
	tiles.erase(key)

func discard_tile_build() -> void:
	if building_settlement != null:
		building_settlement.queue_free()
		building_settlement = null
	if building_ecology != null:
		building_ecology.queue_free()
		building_ecology = null
	tile_steps.clear()
	building_cell = UNLOADED_TILE

func tile_in_range(key:Vector2i,cell:Vector2i) -> bool:
	var offset := (key-cell).abs()
	return offset.x<=2 and offset.y<=2

func advance_tile_build(deadline:int,immediate:bool) -> bool:
	while not tile_steps.is_empty():
		if not immediate and Time.get_ticks_usec()>=deadline: return false
		var step:Callable = tile_steps.pop_front()
		step.call()
	return true

func update_tiles() -> void:
	var deadline := Time.get_ticks_usec()+TILE_BUILD_BUDGET_USEC
	var show_detail := view_radius < (5600. if detail_active else 4600.)
	var cell := tile_at(center)
	# Observation sites open at close range and let the player inspect a specimen immediately.
	var direct_landing := synchronous_tile or (first_tile_update and view_radius < 100.)
	first_tile_update = false
	if cell != last_cell or detail_active != show_detail:
		last_cell = cell
		detail_active = show_detail
		pending.clear()
		for key:Vector2i in previous_tiles.keys():
			if not show_detail or not tile_in_range(key,cell): release_previous_tile(key)
		for key:Vector2i in tiles.keys():
			if not show_detail or not tile_in_range(key,cell): remove_tile(key)
		if not show_detail or not tile_in_range(building_cell,cell): discard_tile_build()
		if show_detail:
			for dz in range(-2,3):
				for dx in range(-2,3):
					var next := cell+Vector2i(dx,dz)
					if next != building_cell and not tiles.has(next): pending.append(next)
			pending.sort_custom(func(a:Vector2i,b:Vector2i): return (Vector2(a)*CELL).distance_squared_to(center)<(Vector2(b)*CELL).distance_squared_to(center))
	if building_settlement == null:
		if pending.is_empty(): return
		building_cell = pending.pop_front()
		building_settlement = Settlements.new()
		building_settlement.position = Vector3(building_cell.x*CELL,0,building_cell.y*CELL)
		building_settlement.regional_roads = transport if transport.book else null
		building_settlement.hide()
		add_child(building_settlement)
		var place_index:int = places.nearest(Vector2(building_cell)*CELL)
		var place_position = places.footprints[place_index].grow(12.) if place_index>=0 else null
		tile_steps = building_settlement.build_steps(land,building_cell,seed_value,place_position)
	var key := building_cell
	var settlement := building_settlement
	if building_ecology == null:
		if not advance_tile_build(deadline,direct_landing): return
		building_ecology = Ecology.new()
		building_ecology.position = settlement.position
		building_ecology.fauna = fauna
		building_ecology.tracks = tracks
		building_ecology.hide()
		add_child(building_ecology)
		tile_steps = building_ecology.build_steps(land,key,seed_value,settlement)
	if not advance_tile_build(deadline,direct_landing): return
	var ecology := building_ecology
	var life = Life.new()
	for grass in [ecology.grass_material,ecology.flower_material,ecology.reed_material]:
		grass.set_shader_parameter("meadow_marks",tracks.texture)
		grass.set_shader_parameter("previous_bend",tracks.earlier)
		grass.set_shader_parameter("meadow_origin",tracks.area.position)
	for step: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT]:
		if tiles.has(key+step):
			var neighbour = tiles[key+step][0]
			settlement.join_lane(neighbour,step.x>0)
			neighbour.join_lane(settlement,step.x<0)
	life.position = settlement.position
	life.build(land,key,seed_value,settlement)
	if not weather.is_empty():
		settlement.set_conditions(last_season,weather.wetness,weather.snow,weather.get("wind",Vector2.ZERO))
	add_child(life)
	settlement.show()
	ecology.show()
	tiles[key] = [settlement,ecology,life]
	_apply_farm(tiles[key])
	var tile_center := Vector2(key)*CELL
	if rural!=null and (rural.sites.has(key+land.grid_offset) or (active and target.distance_to(tile_center)<480. and view_radius<650.)):
		register_farmstead(tiles[key])
	if not hazards.reports.is_empty(): update_field_hazards(settlement)
	if previous_tiles.has(key): release_previous_tile(key)
	building_settlement = null
	building_ecology = null
	building_cell = UNLOADED_TILE

func move_target(dest:Vector2) -> void:
	stop_dive()
	transport.followed = ""
	observed=null
	subject_height=.3
	var geo:Vector2 = land.to_map(dest)
	var bounded := geo.clamp(Vector2(-83.95,-47.95),Vector2(83.95,47.95))
	if bounded != geo:
		crossed_atlas_border.emit(geo)
		return
	if on_foot:
		var tile = tiles.get(tile_at(dest))
		if tile != null and tile[0].blocks_walker(dest.x,dest.y) and not tile[0].blocks_walker(target.x,target.y): return
		var water:bool=land.habitat_at(dest.x,dest.y)=="water"
		if sailing and not water: return
		if not sailing and water and not is_finite(bridge_height(dest)) and not transport.along_road(dest): return
	target = dest

func bridge_height(point:Vector2,include_roads:bool=false)->float:
	var deck:float=road_view.surface_height(point) if include_roads else road_view.deck_height(point)
	if transport.book and transport.along_road(point): deck=maxf(deck,transport.surface_y(point))
	var key:=tile_at(point)
	for dz in range(-1,2):
		for dx in range(-1,2):
			var tile=tiles.get(key+Vector2i(dx,dz))
			if tile!=null:
				var local_height:float=tile[0].surface_height(point.x,point.y) if include_roads else tile[0].deck_height(point.x,point.y)
				deck=maxf(deck,local_height)
	return deck

func orbit_pitch()->float:
	if diving: return dive_pitch
	return lerpf(elevation,1.57075,globe_alignment)

func orbit_heading()->float:
	return lerp_angle(heading,0.,globe_alignment)

func globe_alignment_target()->float:
	return smoothstep(85000.,MapCamera.MAX_ALTITUDE*.88,view_radius) if overhead_view else 0.

func toggle_dive()->void:
	if diving: stop_dive()
	else: start_dive()

func start_dive()->void:
	if on_foot or diving or view_radius<=15.: return
	chart.set_mode(0)
	observed=null
	subject_height=.3
	exit_pending=false
	foot_entry_pending=false
	dive_start_pitch=orbit_pitch()
	dive_pitch=dive_start_pitch
	dive_height=maxf(DIVE_FINISH_HEIGHT,view_radius*sin(dive_pitch))
	dive_elapsed=0.
	diving=true
	update_help()

func stop_dive()->void:
	if not diving: return
	diving=false
	heading=orbit_heading()
	globe_alignment=0.
	overhead_view=false
	elevation=dive_pitch
	radius=view_radius
	update_help()

func descend(dt:float)->void:
	# A delayed frame must still arrive at the cloud boundary in visible steps.
	var elapsed:=clampf(dt,0.,.065)
	dive_elapsed+=elapsed
	var eye_y:float=land.height_at(center.x,center.y)+dive_height
	var distance_to_layer:=maxf(flight_weather.layer_base-eye_y,eye_y-flight_weather.layer_top)
	var in_weather:=1.-smoothstep(0.,1800.,distance_to_layer) if flight_weather.cloud_cover>.085 else 0.
	var pace:=lerpf(1.76,.83,in_weather)
	dive_height=maxf(DIVE_FINISH_HEIGHT,dive_height*exp(-pace*elapsed))
	var flight_angle:=lerpf(.54,1.57075,smoothstep(log(12.),log(32000.),log(dive_height)))
	dive_pitch=lerpf(dive_start_pitch,flight_angle,smoothstep(0.,.46,dive_elapsed))
	radius=dive_height/sin(dive_pitch)
	view_radius=radius
	if dive_height<=DIVE_FINISH_HEIGHT and can_land_from_zoom():
		stop_dive()
		toggle_foot(true)

func camera_altitude()->float:
	if on_foot: return view_inspection_height
	var below:=Vector2(camera.position.x,camera.position.z)
	return maxf(MapCamera.MIN_ALTITUDE,camera.position.y-land.height_at(below.x,below.y)+Land.curve_drop(below,center))

func walker_surface(x:float,z:float)->float:
	return maxf(land.height_at(x,z),bridge_height(Vector2(x,z),true))

func move_camera(dt:float=0.) -> void:
	var inspecting:=on_foot and view_inspection_height<MapCamera.EYE_HEIGHT
	var ground_height:float = land.drawn_height_at(center.x,center.y) if inspecting else land.height_at(center.x,center.y)
	if on_foot and not sailing: ground_height=maxf(ground_height,bridge_height(center,true))
	var aim := Vector3(center.x,ground_height+subject_height,center.y)
	var bearing:=orbit_heading()
	var back := Vector3(sin(bearing),0,cos(bearing))
	# Keep the map marker on the road centreline. Follow the animal in
	# the travelling lane, including when a bridge rises above the terrain.
	var crew = transport.actors.get(transport.followed)
	if crew and not on_foot:
		aim = crew.position + Vector3.UP*(.98 if crew.donkey else 1.16)
		if crew.neck: aim -= crew.basis.z*.39
	camera.near = clampf(view_radius*.00006,.07,75.)
	camera.far = maxf(Land.SKYLINE_RANGE*1.3,view_radius*9.)
	if on_foot:
		camera.near = clampf(view_inspection_height*.12,.001,.07)
		if third_person and not sailing and view_inspection_height>=MapCamera.EYE_HEIGHT:
			var follow := Vector3(sin(heading),0,cos(heading))
			var across:=Vector3(follow.z,0.,-follow.x)*.405
			camera.position = Vector3(center.x,ground_height,center.y)+Vector3.UP*(1.49+elevation*.85)+follow*FOLLOW_DISTANCE+across
			camera.position.y = maxf(camera.position.y,land.height_at(camera.position.x,camera.position.z)+.42)
			camera.look_at(Vector3(center.x,ground_height+1.125,center.y)+across)
			if walker_body!=null:
				walker_body.show()
				walker_body.position=Vector3(center.x,ground_height,center.y)
				var moving := walker_was.is_finite() and walker_was.distance_to(center)>.002
				walker_was = center
				walker_body.present(moving,dt,heading,Preferences.pressed("run"),transport.actors)
		else:
			if walker_body!=null: walker_body.hide()
			camera.position = Vector3(center.x,ground_height+view_inspection_height,center.y)
			var tilt := MapCamera.inspection_pitch(view_inspection_height,elevation)
			camera.look_at(camera.position+MapCamera.aim_direction(heading,tilt))
		if view_inspection_height<MapCamera.EYE_HEIGHT:
			scale_bar.measure(camera,Vector3(center.x,ground_height,center.y),Vector2.ONE)
		if sailing:
			var wind:Vector2 = weather.get("wind",Vector2.ZERO)
			var swell := .018+.13*smoothstep(6.,22.,wind.length())
			boat.position = aim+Vector3.UP*(-.3+swell*sin(weather_elapsed*1.65))
			boat.rotation = Vector3(swell*sin(weather_elapsed*1.76),heading,swell*.73*sin(weather_elapsed*2.22))
			boat.visible=view_inspection_height>=1.2
	else:
		if walker_body!=null: walker_body.hide()
		var tilt:=orbit_pitch()
		camera.position = aim+(back*cos(tilt)+Vector3.UP*sin(tilt))*view_radius
		var clearance := (.34 if observed_kind in ["fish","deer","wader"] else .12) if observed != null else 1.68
		camera.position.y = maxf(camera.position.y,land.height_at(camera.position.x,camera.position.z)+clearance)
		camera.look_at(aim)
		scale_bar.measure(camera,aim,Vector2.ONE)
	if camera_blend>0.:
		camera.transform=camera.transform.interpolate_with(camera_from,smoothstep(0.,1.,camera_blend))
		camera.position.y=maxf(camera.position.y,land.height_at(camera.position.x,camera.position.z)+MapCamera.MIN_ALTITUDE)
	chart.aim_camera()

func surface_hit(pixel:Vector2) -> Variant:
	var origin := camera.project_ray_origin(pixel)
	var ray := camera.project_ray_normal(pixel)
	var dist := camera.near
	var previous := 0.
	while dist < camera.far:
		var p := origin+ray*dist
		if p.y <= land.height_at(p.x,p.z)-Land.curve_drop(Vector2(p.x,p.z),center):
			for step in 12:
				var mid := (previous+dist)*.5
				p = origin+ray*mid
				if p.y > land.height_at(p.x,p.z)-Land.curve_drop(Vector2(p.x,p.z),center): previous=mid
				else: dist=mid
			p = origin+ray*dist
			return Vector2(p.x,p.z)
		previous = dist
		dist = dist*1.45+camera.near
	return null

func zoom(inward:bool, _pixel:Vector2,through_input:bool=false) -> void:
	stop_dive()
	if on_foot:
		if inward or inspection_height<MapCamera.EYE_HEIGHT:
			inspection_height=MapCamera.step_height(inspection_height,inward)
			update_help()
		else: toggle_foot(true)
		return
	if foot_entry_pending:
		if inward or queued_close_height<MapCamera.EYE_HEIGHT:
			queued_close_height=MapCamera.step_height(queued_close_height,inward)
			return
		foot_entry_pending=false
	if inward:
		exit_pending=false
		if radius <= 4.1:
			foot_entry_pending=through_input and not can_land_from_zoom()
			if not foot_entry_pending: toggle_foot(true)
			return
		radius = maxf(4.,radius*MapCamera.STEP)
	else:
		if connects_to_globe: overhead_view=true
		radius /= MapCamera.STEP
		if radius >= exit_radius:
			radius=exit_radius
			if through_input: exit_pending=true
			else: closed.emit()

func can_land_from_zoom()->bool:
	return view_radius<=5.3 and (city_list.is_empty() or tiles.has(tile_at(target)))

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
	if event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed and not event.echo:
		if diving: stop_dive()
		elif chart.mode>0: chart.choose(0)
		else: return
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_T and on_foot and not sailing:
		toggle_third_person()
		get_viewport().set_input_as_handled()
		return
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		stop_dive()
		if chart.mode>0: chart.drag(event.relative)
		else:
			heading = (heading if on_foot else orbit_heading())-event.relative.x*MapCamera.LOOK_SENSITIVITY
			if not on_foot:
				elevation=orbit_pitch()
				globe_alignment=0.
				overhead_view=false
			var pitch_delta:float=event.relative.y*MapCamera.LOOK_SENSITIVITY
			elevation = clampf(elevation-pitch_delta,-MapCamera.WALK_PITCH_LIMIT,MapCamera.WALK_PITCH_LIMIT) if on_foot else clampf(elevation+pitch_delta,MapCamera.ORBIT_PITCH_MIN,MapCamera.ORBIT_PITCH_MAX)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and (not on_foot or inspection_height<MapCamera.EYE_HEIGHT):
		var span:=view_inspection_height if on_foot else view_radius
		var pan:=MapCamera.ground_drag(camera,event.relative,span)
		move_target(target+Vector2(pan.x,pan.z))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom(event.button_index==MOUSE_BUTTON_WHEEL_UP,event.position,true)
		elif event.button_index==MOUSE_BUTTON_LEFT and event.double_click and not on_foot:
			stop_dive()
			var picked:int = places.pick(camera,event.position)
			if picked>=0: visit_requested.emit(picked)
			else:
				var hit = surface_hit(event.position)
				if hit!=null: move_target(hit)
		else: return
	else: return
	if is_inside_tree(): get_viewport().set_input_as_handled()

# A footprint is transient. Wildlife identity and feeding history stay with
# the campaign even when this small texture moves to another district.
func ground_contact(dt:float) -> void:
	if not active or (not on_foot and view_radius>112.):
		tracks.previous=Vector3.INF
		return
	var moved:=tracks.recenter(center)
	var foot:=Vector3(center.x,0.,center.y) if on_foot and not sailing else Vector3.INF
	var prior_blend:=tracks.blend
	var amount:=tracks.tick(dt,floori(world_hour),foot)
	if amount<0. and not moved and prior_blend==tracks.blend:return
	var dirty:=moved or (amount>=0. and (not tracks.cells.is_empty() or tracks.texture_dirty))
	for tile in tiles.values():
		var eco:Ecology=tile[1]
		var delta:=Vector2(eco.position.x,eco.position.z)-center
		if moved or (absf(delta.x)<352. and absf(delta.y)<352.):
			for mat in [eco.grass_material,eco.flower_material,eco.reed_material]:
				if moved:mat.set_shader_parameter("meadow_origin",tracks.area.position)
				mat.set_shader_parameter("bend_blend",tracks.blend)
		if amount<0.:continue
		for animal:Dictionary in eco.herd:
			if not animal.has("rig") or not animal.rig.visible:continue
			var p:Vector3=animal.body.position+eco.position
			if not tracks.area.has_point(Vector2(p.x,p.z)):continue
			tracks.trace(animal,amount,eco.position,land.drawn_height_at(p.x,p.z),eco.hoof_height)
			dirty=true
		for bird in eco.birds:tracks.trace_wader(bird,eco.position,eco.hoof_height)
	if dirty or tracks.texture_dirty:tracks.flush()

func present(dt:float, local:Dictionary, season:int, hour:float, running:bool, sky_name:String) -> void:
	weather = local
	weather_elapsed += dt
	hazards.tremor(camera,dt)
	last_season = season
	var motion := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	motion += Preferences.movement()
	if motion.length_squared()>.01:
		var speed := (4.2 if Preferences.pressed("run") else 1.65) if on_foot else maxf(5.,view_radius*.65)
		if on_foot: speed *= view_inspection_height/MapCamera.EYE_HEIGHT
		var delta:=motion.normalized().rotated(-heading if on_foot else -orbit_heading())*dt*speed
		if on_foot and not sailing and not transport.actors.is_empty():
			const Space=preload("res://atlas/pedestrian_space.gd")
			var here:=Vector3(target.x,walker_surface(target.x,target.y),target.y)
			var travel:=Vector3(delta.x,0.,delta.y)
			var clipped:=Space.clip(here,travel,[],Space.traffic_space(here,travel,transport.actors))
			delta=Vector2(clipped.x,clipped.z)
		move_target(target+delta)
	var weight := 1.-exp(-12.*dt*Preferences.response)
	if observed:
		var animal=observed.get_ref()
		if is_instance_valid(animal) and animal.is_inside_tree() and (animal.visible or observed_kind=="fish"):
			var pos:Vector3=animal.global_position
			if observed_kind=="fish" and animal is MeshInstance3D: pos += animal.global_basis.x*.45
			target=Vector2(pos.x,pos.z)
			var focus_height := float(FieldSpecies.ENTRIES[observed_kind][3])
			if animal.has_meta("animal_id"): focus_height = .86 if observed_kind=="deer" else .04
			subject_height = pos.y-land.height_at(pos.x,pos.z)+focus_height
			if observed_kind=="fish": subject_height = maxf(.12,subject_height)
		else:
			observed=null
			subject_height=.3
	var road_target = transport.follow_position(world_hour)
	if road_target != null:
		target = road_target
	center = target if on_foot or road_target != null else center.lerp(target,weight)
	var map_center:Vector2=land.to_map(center)
	flight_weather.set_column(dt,local,maxf(0.,land.base_height(map_center)))
	if diving: descend(dt)
	else: view_radius = MapCamera.ease_distance(view_radius,radius,weight)
	globe_alignment=lerpf(globe_alignment,globe_alignment_target(),weight)
	view_inspection_height=MapCamera.ease_distance(view_inspection_height,inspection_height,weight)
	if absf(view_inspection_height-inspection_height)<.00005: view_inspection_height=inspection_height
	camera_blend=maxf(0.,camera_blend-dt*5.)
	if exit_pending and view_radius>=exit_radius*.998 and (not connects_to_globe or globe_alignment>=.998):
		view_radius=exit_radius
		move_camera()
		exit_pending=false
		closed.emit()
		return
	if foot_entry_pending and can_land_from_zoom():
		var close_height:=queued_close_height
		toggle_foot(true)
		if on_foot: inspection_height=close_height
	if not city_list.is_empty() and view_radius<1200. and center.length_squared()>32768.*32768. and not rebase_pending:
		rebase_pending=true
		rebase_requested.emit()
	var heavens := local if local.has("sun_dir") else Almanac.sample(season*6*Almanac.TERM_HOURS+hour,34.0,103.0)
	chart.present(heavens)
	land.refresh(center,minf(view_radius,view_inspection_height) if on_foot else view_radius)
	move_camera(dt)
	var altitude:=camera_altitude()
	effects.present(dt,local,camera,0. if on_foot else altitude)
	preload("res://atlas/wardrobe.gd").set_wind(effects.wind)
	preload("res://atlas/wardrobe.gd").set_wet(clampf(float(local.get("wetness", 0.)), 0., 1.))
	if street_audio!=null:
		street_audio.present(dt,on_foot and not sailing and motion.length_squared()>.01,Preferences.pressed("run"),false,false,hour>=19. or hour<6.,1. if on_foot else .2)
	flight_weather.present(dt,camera,altitude,land.projected_origin,center,heavens,effects.wind,effects.flash)
	local["surface_wind"] = effects.wind
	road_view.update_view(center,view_radius,local)
	land.set_conditions(season,local)
	update_tiles()
	if transport.book:
		transport.material_override.set_shader_parameter("wet",local.wetness)
		transport.material_override.set_shader_parameter("snow",local.snow)
		transport.refresh(center,view_radius,world_hour)
		for crew in transport.actors.values():crew.exposure(season,local)
	if road_target != null: move_camera()
	places.update_view(center,view_radius,not diving)
	var hourly := farm_hour!=floori(world_hour) or farm_season!=season
	farm_hour = floori(world_hour)
	farm_season = season
	for tile in tiles.values():
		if tile[0].has_meta("farm_cell"):
			if hourly: _refresh_parcels(tile,rural.sites[tile[0].get_meta("farm_cell")])
			else: tile[2].sync_farm(world_hour)
		tile[1].present(dt,season,hour,local,world_hour,active and on_foot)
		tile[2].present(dt,season,hour,local)
	ground_contact(dt)
	# Keep the first shadow cascade dense enough for feet at ground scale.
	var close_shadows:=on_foot or view_radius<18.
	sun.directional_shadow_max_distance=42. if close_shadows else 170.
	sun.shadow_bias=.029 if close_shadows else .1
	sun.shadow_normal_bias=.78 if close_shadows else 2.
	sun.shadow_enabled = view_radius < 450.
	sun.shadow_opacity = 1.-.60*smoothstep(.45,.96,local.cloud)
	Almanac.illuminate(atmosphere,sun,heavens,local.cloud,effects.flash,effects.bolt_azimuth)
	Almanac.set_sky_position(atmosphere,altitude)
	var above_weather:=smoothstep(600.,12500.,altitude)
	var ground_haze:float = (.000009+.000042*pow(float(local.humidity),2.))*(1.-above_weather)
	var local_extinction:float = .000008+.00019*local.fog+.00010*local.precip+ground_haze
	var aerial_extinction:float = (.018+.074*local.fog+.035*local.precip)/maxf(altitude,1.)
	atmosphere.fog_density=lerpf(local_extinction,aerial_extinction,above_weather)
	atmosphere.fog_aerial_perspective=lerpf(.32,.08,above_weather)
	atmosphere.fog_sky_affect=lerpf(.12,.015,above_weather)
	atmosphere.ambient_light_energy+=(1.-float(heavens.daylight))*.065*above_weather
	atmosphere.adjustment_enabled=true
	Almanac.present_air(atmosphere,local,float(heavens.daylight),on_foot or view_radius<180.,altitude)
	hud_timer -= dt
	if hud_timer<=0.:
		hud_timer = .10 if diving else .25
		var geo:Vector2 = land.to_map(center)
		var biome:String = land.habitat_at(center.x,center.y)
		var place_name: String = HABITATS[biome]
		if biome in ["water","shore"]:
			var river := preload("res://atlas/natural_world.gd").river_at(geo, land.hydro_at(geo, land.base_height(geo)))
			if not river.is_empty(): place_name = river + " · " + place_name
		var local_season := preload("res://atlas/seasonal_climate.gd").calendar_caption(["春","夏","秋","冬"][season],local)
		status.text = "%s　　东经 %.3f°　北纬 %.3f°　　%s · 地方时 %02d 时 · %s　%d°C" % [place_name if place_name.contains(" · ") else surface_caption(local),103.+geo.x/2.8,34.-geo.y/2.4,str(local.get("term_caption",Almanac.TERMS[season*6]))+" · "+local_season,floori(hour),sky_name,roundi(local.temp)]
		status.text += "　·　视高 "+MapCamera.altitude_text(altitude)
		if not transport.followed.is_empty(): status.text += "　"+transport.caption
		if observed and is_instance_valid(observed.get_ref()):
			var subject=observed.get_ref()
			var id:String=subject.get_meta("animal_id","")
			if not id.is_empty():
				status.text += "　·　%s %d 号" % [id.get_slice("/",4),int(id.get_slice("/",5))+1]
				if subject is MeshInstance3D and not subject.visible:
					status.text+=" · 潜入水下"
		status.text += hazards.report_caption
		update_help()
		var speed:float = effects.wind.length()
		weather_details.text = "%s　·　%s %.1f m/s　·　湿度 %d%%" % [local.get("climate","当地气候"),WorldWeather.wind_caption(speed),speed,roundi(local.humidity*100.)]
		if local.snow>.06: weather_details.text += "　·　地面有积雪"
		nearby = places.nearest(center)
		enter_button.visible = nearby>=0 and places.distance_to_place(center,nearby)<=5000.
		if enter_button.visible: enter_button.text = "进入"+str(city_list[nearby][0])
		village_button.visible = false
		wildlife_button.visible = has_wildlife()
		for tile in tiles.values():
			tile[0].set_conditions(season,local.wetness,local.snow,local.get("wind",Vector2.ZERO))
			if not tile[0].anchors.is_empty(): village_button.visible = true
		var near_farm := nearest_farmstead() if rural!=null else []
		farm_button.visible = not near_farm.is_empty()
		if farm_button.visible and view_radius<400. and not near_farm[0].has_meta("farm_cell"):
			var road: Vector3 = near_farm[0].anchors.road
			if target.distance_to(Vector2(road.x,road.z))<240.: register_farmstead(near_farm)
		if farm_book.visible:
			if tiles.has(farm_book.current.cell-land.grid_offset): farm_book.refresh()
			else: farm_book.hide()
		pause_button.text = "暂停推演" if running else "继续推演"

func surface_caption(local:Dictionary) -> String:
	var biome:String = land.habitat_at(center.x,center.y)
	if on_foot and not sailing and is_finite(bridge_height(center)): return "桥面"
	if biome=="water" and local.get("marine",false): return "海洋"
	return HABITATS[biome]
