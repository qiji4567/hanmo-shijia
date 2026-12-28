extends Node3D

const Preferences = preload("res://atlas/map_preferences.gd")

const Field = preload("res://atlas/field_observations.gd")
const Market = preload("res://atlas/market_stories.gd")
const Poultry = preload("res://atlas/village_poultry.gd")
const HAWK_VIEW := 14
const YARD_VIEW := 15
const DUSK_VIEW := 16
const RAIN_NIGHT_VIEW := 17
const MEADOW_EDGE := Vector3(-17.30,1.,64.25)

signal observation_requested(subject: Dictionary)
signal closed
signal resident_requested(person_id: String)
signal zoomed_out
signal crossed_boundary(offset:Vector2,walking:bool)
signal relocated
signal depart_requested(destination:String)
signal ride_requested(destination:String)
signal short_ride_requested
signal slice_requested(kind:String)
signal advance_requested
signal season_requested
signal term_requested(index:int)
const Almanac = preload("res://atlas/almanac.gd")
const Scenery = preload("res://atlas/disaster_scenery.gd")
var hazards := Scenery.new()
var traces := Node3D.new()
const Crop := preload("res://atlas/field_crop.gd")
var farm: Dictionary = Crop.DEFAULT.duplicate()
var farmsteads := preload("res://atlas/district_farmsteads.gd").new()
var grain_rows: MultiMeshInstance3D
var field_inventory := Field.new()
var field_points := PackedVector3Array()
var grain_material := ShaderMaterial.new()
var slide_site := Vector2.INF
const Places = preload("res://atlas/settlement_catalog.gd")
const CityLayout = preload("res://atlas/city_layout.gd")
const MapCamera = preload("res://atlas/map_camera.gd")
const WalkerBody = preload("res://atlas/walker_body.gd")
const MeshLod = preload("res://atlas/mesh_lod.gd")
const SliceDetail = preload("res://atlas/slice_detail.gd")
const StreetAudio = preload("res://atlas/street_audio.gd")
const Census = preload("res://atlas/census.gd")
const CrowdField = preload("res://atlas/crowd_field.gd")
const EYE_HEIGHT = MapCamera.EYE_HEIGHT
const WALK_SPEED = 1.45
const FOLLOW_DISTANCE = 2.96
var land=preload("res://atlas/district_land.gd").new()
var nature=preload("res://atlas/local_nature.gd").new()
var poultry: Poultry
var camera:=Camera3D.new()
var walker:=CharacterBody3D.new()
var households = preload("res://atlas/district_households.gd").new()
var walker_body:Node3D
var third_person:=false
var person_button:Button
var townsfolk=preload("res://atlas/townsfolk.gd").new()
var lamp:=DirectionalLight3D.new()
var oil_lamps=preload("res://atlas/oil_lamps.gd").new()
var shop_daylight=preload("res://atlas/shop_daylight.gd").new()
var atmosphere:=Environment.new()
var effects = preload("res://atlas/ground_weather.gd").new()
var street_audio:Node
var slice_detail:Node3D
var crowd_field:Node3D
var lod_close:=false
var flight_weather = preload("res://atlas/flight_weather.gd").new()
var weather_origin := Vector2.ZERO
var rain:CPUParticles3D = effects.rain
var street_details
var exposed_surfaces: Array[ShaderMaterial] = []
var elapsed_climate:=1.
var heading:=0.
var elevation:=.22
var radius:=72.
var target:=Vector3(0,6,40)
var watching_pack := false
var frame_pack_zoom := false
var view_target:=Vector3.ZERO
var view_radius:=72.
var view_heading:=0.
var view_elevation:=.22
var flight_elevation:=.54
var on_foot:=false
var inspection_height:=EYE_HEIGHT
var view_inspection_height:=EYE_HEIGHT
var camera_from:=Transform3D.IDENTITY
var camera_blend:=0.
var walking_pending:=false
var zoom_out_pending:=false
var queued_close_height:=EYE_HEIGHT
var selection:=0
var sky_watch:=false
const WorldWeather = preload("res://atlas/world_weather.gd")
var chart = preload("res://atlas/constellation_view.gd").new()
var click_origin := Vector2.INF
var elapsed:=0.
var field_seed := 0
var field_season := 0
var field_menu: MenuButton
var hearths := preload("res://atlas/district_hearths.gd").new()
var following: Node3D
var following_name := ""
var arrived_note := ""
var arrived_until := 0.
var follow_menu := MenuButton.new()
var animal_menu := MenuButton.new()
var tracked_animal: Dictionary = {}
var tracked_sparrow := -1
var tracking_height := 0.
var dusk_button := Button.new()
var local_hour := 10.
signal dusk_requested
var town_name:=""
var town_rank:=Places.Rank.COUNTY
var city_layout:Dictionary
var city_book=preload("res://atlas/city_register.gd").new()
var leisure=preload("res://atlas/city_leisure.gd").new()
var walk_bounds:=Rect2()
var context_text:=Label.new()
var speak_button:=Button.new()
var shutter_button:=Button.new()
var shutter_action=preload("res://atlas/walker_shutter.gd").new()
var stop_button:=Button.new()
var street_marker:=Label3D.new()
var nearby_resident:=-1
var watched:=-1
var watch_focus:=0
var watch_fov:=58.
const RESIDENT_FOCUS=["全身","手边","步态","眉眼"]
var guide:=PackedVector2Array()
var guide_index:=0
var guide_name:=""
var dialogue:=""
var dialogue_until:=0.
var context_timer:=0.
var caption:=Label.new()
var market_row := HBoxContainer.new()
var market_chat := Button.new()
var market_speech := Label.new()
var merchant: Node3D
var merchant_voice: Array = []
var market_journal
var market_flask
var flask_hand: Node3D
var flask_button: Button
var last_line := 0
var line_until := 0.
var vendor_greeting:=-INF
var instructions:=Label.new()
var viewpoint:=OptionButton.new()
var controls:=CanvasLayer.new()
var clean_view:=false
var wardrobe=preload("res://atlas/wardrobe_panel.gd").new()
var cloth_market=preload("res://atlas/cloth_market.gd").new()
var visit_actions:=HFlowContainer.new()
var return_button:Button
var map_scale=preload("res://atlas/scale_bar.gd").new()
var last_report:Dictionary={}
var road_book
var world_hour := 10.
var traffic := preload("res://atlas/district_traffic.gd").new()
var traffic_label := Label.new()
var warehouse_label := Label.new()
var road_panel:=VBoxContainer.new()
var destination_picker:=OptionButton.new()
var quote_label:=Label.new()
var receipt_label:=Label.new()
var road_kind:=-1
var road_day:=-1
var quote_minute := -1
var depart:=Button.new()
var sell_batch := Button.new()

func build(name_value:String,seed_value:int,altitude:float,font:Font,rank:int=-1, village_world=null, registry=null)->void:
	field_seed=seed_value
	town_name=name_value
	town_rank=Places.tier(name_value) if rank < 0 else rank
	city_layout=CityLayout.make(town_rank, Places.fortified(town_name))
	add_child(land)
	land.build(seed_value, altitude, city_layout, name_value)
	walk_bounds=Rect2(-land.LIMIT,-land.LIMIT,2.*land.LIMIT,2.*land.LIMIT).merge(city_layout.bounds.grow(160.))
	grain_material.shader=preload("res://atlas/country_farm.gdshader")
	grain_material.set_shader_parameter("soil_scan",preload("res://atlas/surfaces/brown_mud_dry.jpg"))
	add_child(Scenery.field_soil(land,grain_material))
	if village_world != null and village_world.has_method("farm_view"):
		farm = Crop.state(village_world.farm_view())
	grain_rows = Scenery.millet_field(land,grain_material)
	add_child(grain_rows)
	for i in grain_rows.multimesh.instance_count:
		field_points.append(grain_rows.multimesh.get_instance_transform(i).origin)
	_apply_farm()
	add_child(traces)
	var architecture = preload("res://atlas/city_architecture.gd").new()
	var room_names={}
	if village_world!=null:
		var rooms=preload("res://atlas/village_street.gd").HOUSE_ROOMS
		for house in rooms:
			var site=rooms[house]
			room_names[site]="%s · %s" % [village_world.state.households[house].name,village_world.state.places[site]]
	architecture.build(self,seed_value,town_name,land,town_rank,city_layout,room_names)
	slice_detail=SliceDetail.new()
	add_child(slice_detail)
	slice_detail.build(city_layout,land,town_name,town_rank)
	effects.roofs=land.weather_roofs
	preload("res://atlas/shop_cabinets.gd").furnish(self,land,city_layout.sites)
	preload("res://atlas/shop_joinery.gd").new().furnish(self,land,city_layout.sites)
	exposed_surfaces=architecture.exposed_surfaces
	add_child(nature)
	nature.build(seed_value, name_value, land, architecture.pasture_stones)
	street_details=architecture.details
	land.ground_material.set_shader_parameter("meadow_marks",nature.tracks.texture)
	add_child(farmsteads)
	if registry != null: farmsteads.build(self,registry,font)
	add_child(townsfolk)
	townsfolk.build(town_name,land,town_rank,seed_value,city_layout)
	crowd_field=CrowdField.new()
	add_child(crowd_field)
	crowd_field.build(city_layout,land,town_rank,seed_value)
	add_child(oil_lamps)
	oil_lamps.build(city_layout,land)
	shop_daylight.build(self,land,city_layout.sites)
	add_child(households)
	households.build(town_name,land,town_rank,village_world,architecture.village_doors,architecture.home_porches,farmsteads.workers,farmsteads.dependents)
	if Market.VOICES.has(town_name):
		for row in households.people:
			if row[5] == "摊主":
				merchant = row[0]
				merchant_voice = Market.VOICES[town_name]
				if town_name == "河津镇":
					market_flask = preload("res://atlas/market_flask.gd").new()
					add_child(market_flask)
					flask_hand = row[4][0]
				break
	add_child(hearths)
	hearths.build(architecture,households)
	add_child(traffic)
	add_child(lamp)
	lamp.light_color=Color("#fff0d4")
	lamp.rotation_degrees=Vector3(-35,-32,0)
	lamp.shadow_enabled=true
	lamp.directional_shadow_max_distance=180.
	lamp.directional_shadow_split_1=.065
	lamp.directional_shadow_split_2=.20
	lamp.directional_shadow_split_3=.49
	lamp.directional_shadow_blend_splits=true
	lamp.shadow_bias=.018
	lamp.shadow_normal_bias=.64
	Almanac.install_sky(atmosphere,true)
	atmosphere.sky.sky_material.set_shader_parameter("layered_clouds",true)
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		lamp.light_angular_distance=.53
		atmosphere.ssao_radius=1.08
		atmosphere.ssao_intensity=2.05
		atmosphere.ssao_detail=.78
		atmosphere.ssao_light_affect=.18
		atmosphere.tonemap_exposure=1.02
	# Diffuse sky gives walkways, roof undersides and sun-facing walls different fill.
	# Keep a diffuse bounce term indoors and a sky reflection for rain-polished earth.
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	atmosphere.ambient_light_sky_contribution=.33
	atmosphere.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	atmosphere.ambient_light_color=Color("#d0d8de")
	atmosphere.ambient_light_energy=.53
	atmosphere.fog_enabled=true
	atmosphere.fog_density=.00034
	atmosphere.fog_light_color=Color("#b2c0c6")
	camera.environment=null
	camera.far=8200
	camera.near=.09
	camera.fov=58
	add_child(camera)
	camera.current=true
	add_child(walker)
	walker.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	walker.collision_layer=0
	walker.collision_mask=1
	var body_shape=CapsuleShape3D.new()
	body_shape.radius=.28
	body_shape.height=1.65
	var collision=CollisionShape3D.new()
	collision.shape=body_shape
	collision.position.y=.84
	walker.add_child(collision)
	walker_body=WalkerBody.new()
	walker.add_child(walker_body)
	walker_body.build()
	walker_body.bind_ground(walk_height)
	walker_body.hide()
	effects.rng.seed = seed_value+509
	add_child(effects)
	street_audio=StreetAudio.new()
	add_child(street_audio)
	add_child(flight_weather)
	build_ui(font)
	add_child(street_marker)
	street_marker.font=font
	street_marker.font_size=28
	street_marker.fixed_size=true
	street_marker.pixel_size=.0009
	street_marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	street_marker.modulate=Color("#f0d093")
	street_marker.hide()
	select_view(1)

func set_farm(value: Dictionary) -> void:
	var next := Crop.state(value)
	if next == farm: return
	farm = next
	if grain_rows: _apply_farm()

func bind_regional_birds(meadow:Dictionary,absolute_hour:int)->void:
	var seed_id:=hash([town_name,field_seed,"篱边"])
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_id
	# Place a hunting lane in the grass beside the gate, away from the road.
	# Keep all three stations clear of existing trunks and large stones.
	var delta:=Vector3.ZERO
	var flight=preload("res://atlas/meadow_raptors.gd")
	for attempt in 36:
		var centre:=Vector3(rng.randf_range(-39.,-13.),0.,rng.randf_range(55.,81.))
		var offset:Vector3=centre-Vector3(flight.PATCH.x,0.,flight.PATCH.z)
		var clear:=true
		for point:Vector3 in [flight.PERCH,flight.PATCH,flight.HEDGE]:
			var p:=point+offset
			if not nature.beds.clear_at(Vector2(p.x,p.z),1.3):clear=false
			for trunk:Vector3 in nature.trunks.around(p):
				if Vector2(p.x,p.z).distance_to(Vector2(trunk.x,trunk.z))<1.6+trunk.y:clear=false
		if clear:
			delta=offset
			break
	nature.wildlife.bind_avian(meadow,absolute_hour,delta,seed_id)
	viewpoint.add_item("篱边观鹰",HAWK_VIEW)

func flock_focus()->Vector3:
	var birds=nature.wildlife.avian
	return MEADOW_EDGE+birds.position if birds else MEADOW_EDGE

func bind_liuxi_birds(meadow: Dictionary, yard: Dictionary, absolute_hour: int) -> void:
	nature.wildlife.bind_avian(meadow,absolute_hour)
	poultry = Poultry.new()
	add_child(poultry)
	poultry.position = Vector3(9,land.height_at(9,-32),-32)
	land.ground_material.set_shader_parameter("poultry_yard_center",Vector2(poultry.position.x,poultry.position.z))
	poultry.build(yard,field_seed,absolute_hour)
	viewpoint.add_item("篱边观鹰",HAWK_VIEW)
	viewpoint.add_item("何家鸡舍",YARD_VIEW)

func _apply_farm() -> void:
	households.street_evening.field_state = farm
	Crop.set_material(grain_material,farm)
	grain_material.set_shader_parameter("ditch_water",farm.channel)
	Crop.set_material(land.ground_material,farm)
	Scenery.Farm.dress_field(grain_rows,farm.crop=="稻")
	grain_rows.visible = farm.stage != "fallow"
	Crop.register(field_inventory,field_points,farm)

func focus_farm(index := 0) -> void:
	select_view(5)
	if not farmsteads.plots.is_empty(): farmsteads.select_plot(self,index)

func set_hazards(events: Array, hour: int = -1) -> void:
	var shock := hazards.quake_onset(events,hour)
	if shock > 0.:
		var dust := Scenery.shaken_dust(land,shock)
		add_child(dust)
		dust.emitting = true
	if not hazards.update(events,land.ground_material,false): return
	for trace in traces.get_children(): trace.free()
	land.flood=hazards.strength("flood")
	land.water_material.set_shader_parameter("flood",land.flood)
	var locusts := hazards.strength("locust")
	grain_material.set_shader_parameter("crop_loss",maxf(locusts,hazards.strength("pests")))
	grain_material.set_shader_parameter("drought",hazards.strength("drought"))
	grain_material.set_shader_parameter("leaf_pests",hazards.strength("pests"))
	Scenery.swarm(traces,Scenery.ground_point(land,Scenery.MILLET_PLOT),locusts,field_seed)
	if hazards.levels.has("quake"):
		traces.add_child(Scenery.fissure(land,field_seed,hazards.strength("quake")))
	if hazards.levels.has("landslide"):
		if not slide_site.is_finite(): slide_site=Scenery.slide_position(land)
		var axis:=Scenery.downhill(land,slide_site).normalized()
		land.ground_material.set_shader_parameter("slide_path",Vector4(slide_site.x,slide_site.y,axis.x,axis.y))
		traces.add_child(Scenery.talus(land,slide_site,field_seed,hazards.strength("landslide")))

func focus_hazard(kind: String) -> void:
	stop_following()
	if not hazards.levels.has(kind): return
	var site := Scenery.MILLET_PLOT
	match kind:
		"flood":
			select_view(12)
			return
		"snowstorm":
			select_view(0)
			return
		"quake":
			site=Scenery.FISSURE
		"landslide":
			site=slide_site
	# Keep the nearest named viewpoint selected for returning to normal street walking.
	select_view(6 if kind=="landslide" else (0 if kind=="quake" else 5))
	target=Scenery.ground_point(land,site,1.0)
	radius=48. if kind=="landslide" else (14. if kind=="quake" else 8.5)
	heading=-.45
	elevation=.45 if kind in ["quake","landslide"] else .14
	refresh_camera()

func build_ui(font:Font)->void:
	add_child(controls)
	controls.add_child(chart)
	chart.setup(camera,font,select_sky)
	controls.add_child(map_scale)
	map_scale.font=font
	var panel=PanelContainer.new()
	panel.position=Vector2(16,14)
	var theme=Theme.new()
	theme.default_font=font
	theme.default_font_size=Preferences.font_size
	var background=StyleBoxFlat.new()
	background.bg_color=Color("#172d2de9")
	background.border_color=Color("#b7986760")
	background.set_border_width_all(1)
	background.set_corner_radius_all(5)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: background.set_content_margin(side,10)
	panel.theme=theme
	panel.add_theme_stylebox_override("panel",background)
	controls.add_child(panel)
	var rows=VBoxContainer.new()
	panel.add_child(rows)
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(caption)
	rows.add_child(market_row)
	market_row.hide()
	market_row.add_child(market_chat)
	if merchant != null: market_chat.text = "与%s说话" % merchant_voice[0]
	market_chat.pressed.connect(speak_to_merchant)
	if market_flask != null:
		flask_button = Button.new()
		flask_button.text = "听许苇摇榼"
		flask_button.pressed.connect(hear_flask)
		market_row.add_child(flask_button)
	market_row.add_child(market_speech)
	market_speech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	market_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	market_speech.add_theme_color_override("font_color",Color("#f4d29a"))
	var bar=visit_actions
	bar.custom_minimum_size.x = minf(1138., get_viewport().get_visible_rect().size.x - 54.)
	rows.add_child(bar)
	bar.add_child(viewpoint)
	var rural:=town_rank<Places.Rank.COUNTY
	var places=["村口" if rural else "南门楼","村集" if town_rank==Places.Rank.VILLAGE else "市集",Places.LANDMARKS[town_rank],"河堤","聚落俯瞰" if rural else "全城俯瞰","南郊田庄","郊野全景","林缘观兽","草甸观鸟","布摊与织机","郊外观天"]
	places.append("饼肆街景")
	places.append("河湾沙滩")
	if land.watershed.has_stream: places.append("山溪瀑布")
	for title in places: viewpoint.add_item(title)
	viewpoint.add_item("南门黄昏" if not rural else "村口黄昏",DUSK_VIEW)
	viewpoint.add_item("雨夜市集" if town_rank>Places.Rank.VILLAGE else "雨夜村集",RAIN_NIGHT_VIEW)
	viewpoint.item_selected.connect(func(index: int): select_view(viewpoint.get_item_id(index)))
	var directory:=Button.new()
	directory.text="坊市与百业"
	bar.add_child(directory)
	controls.add_child(city_book)
	city_book.setup(self,font)
	directory.pressed.connect(city_book.open_book)
	controls.add_child(leisure)
	leisure.setup(self,font)
	var leisure_button:=Button.new()
	leisure_button.text="市井游乐"
	leisure_button.pressed.connect(func(): leisure.open_menu())
	bar.add_child(leisure_button)
	var roads_button:=Button.new()
	roads_button.text="驿路"
	roads_button.pressed.connect(func(): road_panel.visible=not road_panel.visible)
	bar.add_child(roads_button)
	if town_rank>=0:
		var night := Button.new()
		night.text = "雨后东市" if town_name=="洛阳" else "漫游街巷"
		night.tooltip_text = "独立美术样街 · WASD 步行，右键环视，P 漫游，Esc 返回"
		night.pressed.connect(open_east_market)
		bar.add_child(night)
	controls.add_child(wardrobe)
	wardrobe.setup(bar,townsfolk,font)
	controls.add_child(cloth_market)
	cloth_market.setup(bar,town_name,font)
	cloth_market.wardrobe_requested.connect(wardrobe.open)
	bar.add_child(Almanac.menu(term_requested.emit,season_requested.emit))
	for info in [["街上步行",street],[places[4],overview],["推演 8 小时",advance_requested.emit],["返回全国",leave]]:
		var button=Button.new()
		button.text=info[0]
		if info[0]=="返回全国": return_button=button
		button.pressed.connect(info[1])
		bar.add_child(button)
	person_button=Button.new()
	person_button.text="第三人称"
	person_button.pressed.connect(toggle_third_person)
	bar.add_child(person_button)
	if households.village_world != null:
		var roster := Button.new()
		roster.text = "村民名册"
		roster.tooltip_text = "查看户籍，也可点选街上的村民"
		roster.pressed.connect(func(): resident_requested.emit(""))
		bar.add_child(roster)
	var field_row := HFlowContainer.new()
	rows.add_child(field_row)
	field_menu = Field.make_menu(observation_subjects, inspect_observation, observation_focus)
	field_row.add_child(field_menu)
	follow_menu.text = "跟看街坊"
	follow_menu.tooltip_text = "选一个街上的人，跟着他走一程"
	follow_menu.about_to_popup.connect(fill_follow_menu)
	follow_menu.get_popup().index_pressed.connect(choose_follow)
	field_row.add_child(follow_menu)
	animal_menu.text = "跟看鸟兽"
	animal_menu.tooltip_text = "近看雀鹰、麻雀、鹿群和狼窝。右键环视，平移或按 Esc 结束跟看"
	animal_menu.about_to_popup.connect(fill_animal_menu)
	animal_menu.get_popup().index_pressed.connect(follow_animal)
	field_row.add_child(animal_menu)
	dusk_button.text = "等到傍晚"
	dusk_button.tooltip_text = "让全村一同过到下午五时三刻"
	dusk_button.pressed.connect(dusk_requested.emit)
	field_row.add_child(dusk_button)
	field_row.add_child(instructions)
	var context_bar:=HBoxContainer.new()
	rows.add_child(context_bar)
	context_bar.add_child(chart.selector)
	var weather_audio := CheckButton.new()
	effects.connect_toggle(weather_audio)
	context_bar.add_child(weather_audio)
	context_bar.add_child(context_text)
	context_text.add_theme_font_size_override("font_size",14)
	context_text.modulate=Color("#f2d8aa")
	context_text.hide()
	context_bar.add_child(speak_button)
	speak_button.text="交谈  E"
	speak_button.pressed.connect(speak_to_neighbor)
	speak_button.hide()
	context_bar.add_child(shutter_button)
	shutter_button.pressed.connect(request_shutter)
	shutter_button.hide()
	context_bar.add_child(stop_button)
	stop_button.text="结束"
	stop_button.pressed.connect(clear_activity)
	stop_button.hide()
	instructions.add_theme_font_size_override("font_size",14)
	rows.add_child(road_panel)
	var route_bar:=HBoxContainer.new()
	road_panel.add_child(route_bar)
	route_bar.add_child(destination_picker)
	destination_picker.item_selected.connect(func(_id:int): refresh_quote())
	depart.text="启程"
	route_bar.add_child(depart)
	depart.pressed.connect(func(): depart_requested.emit(destination_picker.get_item_text(destination_picker.selected)))
	var ride:=Button.new()
	ride.text="骑乘启程"
	ride.pressed.connect(func(): ride_requested.emit(destination_picker.get_item_text(destination_picker.selected)))
	route_bar.add_child(ride)
	var trial:=Button.new()
	trial.text="短途试骑"
	trial.pressed.connect(func(): short_ride_requested.emit())
	route_bar.add_child(trial)
	road_panel.add_child(quote_label)
	traffic_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	road_panel.add_child(traffic_label)
	warehouse_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	road_panel.add_child(warehouse_label)
	road_panel.add_child(sell_batch)
	sell_batch.hide()
	sell_batch.pressed.connect(sell_market_batch)
	road_panel.hide()
	rows.add_child(receipt_label)
	receipt_label.hide()

func setup_roads(book,kind:int,day:int,receipt:String)->void:
	road_book=book
	traffic.setup(book,land,town_name)
	traffic.refresh(world_hour)
	for place in book.neighbors[town_name]:
		destination_picker.add_item(place)
	depart.disabled=destination_picker.item_count == 0
	if depart.disabled: quote_label.text="此地暂无驿路"
	set_road_conditions(kind,day)
	var stock:int=book.received.get(town_name,0)
	receipt_label.text=receipt if receipt!="" else ("本地共收乡货 %d 批" % stock if stock>0 else "")
	receipt_label.visible=receipt_label.text!=""

func sell_market_batch() -> void:
	if town_name != "洛阳" or road_book.campaign_world == null: return
	var price := preload("res://framework/grain_market.gd").sell(road_book.campaign_world)
	if price > 0:
		receipt_label.text = "这批粟米已售出，实收 %d 钱，供下次车队付脚费。" % price
		receipt_label.show()
		refresh_quote()

func set_road_conditions(kind:int,day:int)->void:
	if kind==road_kind and day==road_day: return
	road_kind=kind
	road_day=day
	refresh_quote()

func refresh_quote()->void:
	if not road_book: return
	warehouse_label.text = road_book.freight_report(town_name)
	if destination_picker.selected<0: return
	var destination := destination_picker.get_item_text(destination_picker.selected)
	var info:Dictionary=road_book.quote(town_name,destination,road_kind,road_day,-1,world_hour)
	quote_label.text="%s · 约 %d 公里 · %s · 行程 %d 小时" % [road_book.road_class(town_name,destination),info.km,["晴","多云","雨","雾","雪"][road_kind],info.hours]
	traffic_label.text = traffic.describe(destination)
	if info.cargo!="": quote_label.text+="　随行乡货　%s 1 批" % info.cargo
	if info.cargo == "粟米" and town_name == "柳溪村" and road_book.source_village != null:
		quote_label.text += "（公仓装车 %d 份）" % road_book.VILLAGE_GRAIN_PER_BATCH
	if info.has("supply_note"): quote_label.text+="　" + info.supply_note
	var closure: String = road_book.closure_note(town_name,destination)
	depart.disabled = not closure.is_empty()
	if depart.disabled: quote_label.text += "\n" + closure
	var price := 0
	if town_name == "洛阳" and road_book.campaign_world != null:
		price = preload("res://framework/grain_market.gd").price(road_book.campaign_world)
	sell_batch.visible = price > 0
	sell_batch.text = "市集出售这批粟米 · %d 钱" % price

func open_east_market() -> void:
	if get_tree().paused:
		return
	# Keep the live district and campaign state intact while exploring the sample.
	var overlay := CanvasLayer.new()
	overlay.layer = 100
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(overlay)
	var screen := SubViewportContainer.new()
	screen.stretch = true
	overlay.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := SubViewport.new()
	stage.own_world_3d = true
	screen.add_child(stage)
	var scene = load("res://luoyang/market.tscn").instantiate()
	scene.setup(town_name,town_rank,field_seed,households.street_evening.field_weather,field_season)
	scene.return_requested.connect(func():
		get_viewport().set_input_as_handled()
		overlay.queue_free()
		_resume_market.call_deferred())
	stage.add_child(scene)
	get_tree().paused = true
	controls.hide()
	hide()
	screen.focus_mode = Control.FOCUS_ALL
	screen.grab_focus()

func _resume_market() -> void:
	show()
	controls.show()
	get_tree().paused = false

func leave()->void:
	closed.emit()

func has_modal()->bool:
	return wardrobe.visible or cloth_market.visible or city_book.visible or leisure.visible

func local_point()->Vector2:
	var pos:=walker.position if on_foot else target
	return Vector2(pos.x,pos.z)

func neighborhood(point:Vector2)->String:
	return CityLayout.neighborhood_at(city_layout,point)

func clear_activity()->void:
	if watched>=0 and watch_focus!=0:camera.fov=watch_fov
	watch_focus=0
	guide.clear()
	guide_name=""
	watched=-1
	nearby_resident=-1
	dialogue=""
	street_marker.hide()
	context_text.hide()
	stop_button.hide()
	speak_button.hide()
	shutter_button.hide()

func visit_frontage(site:Dictionary)->void:
	clear_activity()
	var door:Vector2=site.entrance
	var facing:Vector2=site.building-door
	heading=atan2(-facing.x,-facing.y)
	selection=-1
	viewpoint.select(-1)
	viewpoint.text=site.name
	start_walk(Vector3(door.x,0,door.y))
	dialogue="已到"+str(site.name)+"门前"
	dialogue_until=elapsed+4.
	context_timer=0.

func guide_to(site:Dictionary)->void:
	clear_activity()
	if not on_foot: walk_at_focus()
	guide=CityLayout.route(city_layout,local_point(),site.entrance)
	guide_index=0
	guide_name=site.name
	context_timer=0.

func observe_resident(index:int)->void:
	stop_following()
	clear_activity()
	var p:Dictionary=townsfolk.resident_state(index)
	if p.is_empty():return
	watched=index
	watch_fov=camera.fov
	on_foot=false
	if walker_body!=null: walker_body.hide()
	clear_zoom_requests()
	sky_watch=false
	target=p.position+Vector3.UP*1.1
	selection=-1
	viewpoint.select(-1)
	viewpoint.text=p.name
	radius=4.4
	elevation=.125
	var facing:Vector2=p.facing
	heading=atan2(facing.x,facing.y)+.36
	refresh_camera()
	context_timer=0.

func resident_focus_point(person:Dictionary)->Vector3:
	if watch_focus==0:return person.position+Vector3.UP*1.1
	var row=[]
	if watched<townsfolk.people.size():row=townsfolk.people[watched]
	elif townsfolk.local_people.has(watched):row=townsfolk.local_people[watched].figure
	var height:float=[1.1,1.14,.31,1.50][watch_focus]
	if row.is_empty():return person.position+Vector3.UP*height
	var actor:Node3D=row[0]
	if actor.has_meta("housekeeping"):
		var job=actor.get_meta("housekeeping")
		if job.active:
			if watch_focus==1:
				var midpoint:Vector3=job.hand_goals[0].lerp(job.hand_goals[1],.60)
				return actor.transform*(midpoint+Vector3.UP*.114)
			if watch_focus==3:return actor.transform*actor.get_meta("head").position
	var offset=Vector3(0.,height,-.13 if watch_focus==1 else .0)
	return actor.position+actor.basis*offset

func cycle_resident_focus()->void:
	if watched<0 or on_foot:return
	watch_focus=(watch_focus+1)%RESIDENT_FOCUS.size()
	var person:Dictionary=townsfolk.resident_state(watched)
	target=resident_focus_point(person)
	radius=[4.4,1.85,1.49,1.20][watch_focus]
	elevation=[.125,.12,.072,.015][watch_focus]
	camera.fov=watch_fov if watch_focus==0 else 36.
	clear_zoom_requests()
	context_timer=0.

func shutter_option()->String:
	if not on_foot or shutter_action.active or view_inspection_height<EYE_HEIGHT:return ""
	var window=shop_daylight.nearest(walker.position)
	if not is_instance_valid(window):return ""
	if leisure.nearby_index()>=0:return ""
	if window.staffed:return window.staff_option(townsfolk,walker.position)
	var option:String=shutter_action.option(window,walker.position)
	if option.is_empty():return ""
	# A viewpoint can be entered by selecting a location. Reject an embedded
	# start so wall recovery cannot displace a player attempting to reach.
	var body=walker.get_child(0) as CollisionShape3D
	var clear=PhysicsShapeQueryParameters3D.new()
	clear.shape=body.shape
	clear.collision_mask=1
	clear.transform=body.global_transform
	clear.exclude=[walker.get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(clear,1).is_empty():return ""
	return option

func request_shutter()->bool:
	if shutter_option().is_empty():return false
	var window=shop_daylight.nearest(walker.position)
	if not window.staffed:
		return shutter_action.begin(self,window)
	var answer:String=window.ask_staff(townsfolk,walker.position)
	if answer.is_empty():return false
	dialogue=answer
	dialogue_until=elapsed+3.4
	context_timer=.0
	shutter_button.hide()
	return true

func speak_to_neighbor()->void:
	if not on_foot:return
	find_neighbor()
	if nearby_resident<0:return
	var reply:Dictionary=townsfolk.talk_to(nearby_resident,walker.position)
	dialogue="%s　「%s」"%[reply.name,reply.text]
	dialogue_until=elapsed+8.
	context_timer=0.

func find_neighbor()->void:
	nearby_resident=-1
	var nearest:=6.
	var candidates:Array=townsfolk.neighborhood_residents()
	for i in townsfolk.people.size():
		if townsfolk.people[i][0].visible: candidates.append(townsfolk.resident_state(i))
	for p:Dictionary in candidates:
		if p.status=="休息":continue
		var dist:float=walker.position.distance_to(p.position)
		if dist<=nearest:
			nearest=dist
			nearby_resident=p.index

func update_activity(dt:float)->void:
	if watched>=0:
		var seen:Dictionary=townsfolk.resident_state(watched)
		target=resident_focus_point(seen)
	context_timer-=dt
	if context_timer>0:return
	context_timer=.32
	var text:=""
	if on_foot: find_neighbor()
	else: nearby_resident=-1
	var option=shutter_option()
	shutter_button.visible=not option.is_empty()
	if shutter_button.visible:shutter_button.text=option+"  F"
	speak_button.visible=nearby_resident>=0
	stop_button.visible=watched>=0 or not guide.is_empty()
	if watched>=0:
		var person:Dictionary=townsfolk.resident_state(watched)
		text="%s　·　%s%d岁　%s　｜　%s"%[person.name,person.sex,person.age,person.role,person.action]
	elif on_foot and not guide.is_empty():
		var here:=local_point()
		while guide_index<guide.size() and here.distance_to(guide[guide_index])<3.:
			guide_index+=1
		if guide_index==guide.size():
			dialogue="已到"+guide_name+"门前"
			dialogue_until=elapsed+5.
			guide.clear()
			street_marker.hide()
		else:
			var next:=guide[guide_index]
			street_marker.position=Vector3(next.x,walk_height(next.x,next.y)+2.5,next.y)
			street_marker.text="%s　%.0f 米"%["门前" if guide_index==guide.size()-1 else "街口",here.distance_to(next)]
			street_marker.visible=not clean_view
			text="前往%s　·　下一个路标 %.0f 米"%[guide_name,here.distance_to(next)]
	if not dialogue.is_empty() and elapsed<dialogue_until:
		text=dialogue
	elif nearby_resident>=0:
		var neighbor:Dictionary=townsfolk.resident_state(nearby_resident)
		text+=("　｜　" if not text.is_empty() else "")+"%s · %s，%s"%[neighbor.name,neighbor.role,neighbor.action]
	if leisure.nearby_index()>=0 and elapsed>=dialogue_until:
		text+=("　｜　" if not text.is_empty() else "")+"F  参与此处游乐"
	context_text.text=text
	context_text.visible=not text.is_empty()

func select_view(i:int)->void:
	if i == DUSK_VIEW or i == RAIN_NIGHT_VIEW:
		var kind := "dusk" if i == DUSK_VIEW else "rain_night"
		# OptionButton changes the selection before emitting item_selected.
		# Keep the previous view until the atlas finds a valid time.
		if slice_requested.has_connections():
			viewpoint.select(viewpoint.get_item_index(selection) if selection >= 0 else -1)
			slice_requested.emit(kind)
		else:
			frame_cinematic_slice(kind)
		return
	clear_activity()
	chart.set_mode(0)
	sky_watch=false
	stop_following()
	selection=i
	watching_pack = i == 7
	frame_pack_zoom = watching_pack
	viewpoint.select(viewpoint.get_item_index(i))
	on_foot=false
	if walker_body!=null: walker_body.hide()
	camera_blend=0.
	clear_zoom_requests()
	match i:
		0:
			if city_layout.walled and town_rank>=Places.Rank.PROVINCE:
				target=Vector3(0,6.6,47)
				radius=44.
				heading=0.
				elevation=.09
			elif city_layout.walled and town_rank>=Places.Rank.COUNTY:
				target=Vector3(0,4.9,46.)
				radius=29.
				heading=0.
				elevation=.08
			elif city_layout.walled:
				target=Vector3(0,4.15,45.)
				radius=30.
				heading=0.
				elevation=.10
			else:
				target=Vector3(0,3.55,40.1)
				radius=24.
				heading=0.
				elevation=.09
		1:
			if merchant == null:
				frame_storefront(city_layout.sites[0])
			else:
				# Frame the staffed stall and its conversation on the market street.
				target=Vector3(8.,1.4,4.1)
				radius=15.
				heading=1.35
				elevation=.18
		2:
			if town_rank>=Places.Rank.CAPITAL:
				target=Vector3(0,6.4,-27.5)
				radius=27.
				heading=0.
				elevation=.10
			elif town_rank>=Places.Rank.COUNTY:
				target=Vector3(0,5.8,-29.0)
				radius=20.
				heading=0.
				elevation=.24
			else:
				target=Vector3(0,4.4,-26.)
				radius=28.
				heading=0.
				elevation=.09
		3:
			target=Vector3(land.river_x(-65),0,-65)
			radius=95.
			heading=1.1
			elevation=.29
		4:
			# Frame the long axis across the viewport. Leave room above the far wall for the HUD.
			heading=1.50
			elevation=.97
			radius=maxf(230.,city_layout.bounds.size.x*1.42)
			var middle:Vector2=city_layout.bounds.get_center()-Vector2(sin(heading),cos(heading))*radius*.062
			target=Vector3(middle.x,land.height_at(middle.x,middle.y)+2.,middle.y)
		5:
			target=Scenery.ground_point(land,Scenery.MILLET_PLOT,.40)
			radius=18.
			heading=-.62
			elevation=.33
		6:
			target=Vector3(0,12,0)
			radius=1640.
			heading=-.35
			elevation=.63
		7:
			target=Vector3(-48,1,89)
			radius=23.
			heading=-.55
			elevation=.23
		8:
			target=Vector3(-19,2.3,65)
			radius=23.
			heading=1.08
			elevation=.30
		9:
			target=Vector3(9.1,1.13,.15)
			radius=4.8
			heading=-.48
			elevation=.16
		10:
			start_walk(Vector3(0,0,158))
			sky_watch=true
			return
		11:
			var shop:=bakery()
			var fixture:Vector2=preload("res://atlas/city_workstations.gd").fixtures(shop).knead
			var workbench:=preload("res://atlas/city_workstations.gd").world(shop,fixture)
			var eye:=preload("res://atlas/city_workstations.gd").world(shop,fixture+Vector2(1.83,2.58))
			frame_street_subject(workbench,1.38,eye,1.61)
		12:
			var p:Vector2=land.watershed.sand_point()
			target=Vector3(p.x,land.height_at(p.x,p.y),p.y)
			radius=57.
			heading=-.57
			elevation=.39
		13:
			var x:float=land.watershed.mouth_x+land.watershed.FALL_RUN
			target=Vector3(x,land.watershed.water_y(land.watershed.FALL_RUN),land.watershed.stream_z(land.watershed.FALL_RUN))
			radius=32.
			heading=-1.2
			elevation=.25
		HAWK_VIEW:
			target = flock_focus()
			radius = 5.85
			heading = -.18
			elevation = .29
		YARD_VIEW:
			target = poultry.position + Vector3.UP*.58
			radius = 7.5
			heading = .82
			elevation = .30
	refresh_camera()

func frame_south_gate()->void:
	target=Vector3(0,6.6,47)
	radius=44.
	heading=0.
	elevation=.09
	refresh_camera()

func frame_dusk_gate()->void:
	if city_layout.walled and town_rank>=Places.Rank.PROVINCE:
		frame_street_subject(Vector2(0.2,46.8),2.6,Vector2(-1.8,33.2),1.78)
	elif city_layout.walled and town_rank>=Places.Rank.COUNTY:
		frame_street_subject(Vector2(0.2,46.2),2.5,Vector2(-1.7,34.0),1.74)
	elif city_layout.walled:
		frame_street_subject(Vector2(0.2,45.),2.5,Vector2(-1.7,32.4),1.74)
	else:
		frame_street_subject(Vector2(0.2,40.1),2.4,Vector2(-1.6,28.6),1.72)
	refresh_camera()

func frame_cinematic_slice(kind:String)->void:
	clear_activity()
	stop_following()
	chart.set_mode(0)
	sky_watch=false
	watching_pack=false
	frame_pack_zoom=false
	on_foot=false
	if walker_body!=null: walker_body.hide()
	camera_blend=0.
	clear_zoom_requests()
	if kind=="dusk":
		selection=DUSK_VIEW
		viewpoint.select(viewpoint.get_item_index(selection))
		frame_dusk_gate()
	else:
		selection=RAIN_NIGHT_VIEW
		viewpoint.select(viewpoint.get_item_index(selection))
		frame_storefront(city_layout.sites[0])
		refresh_camera()

func toggle_third_person()->void:
	third_person=not third_person
	if person_button!=null:
		person_button.text="第一人称" if third_person else "第三人称"
	if walker_body!=null:
		walker_body.visible=(third_person or shutter_action.active) and on_foot
	refresh_camera()

func bakery()->Dictionary:
	for site:Dictionary in city_layout.sites:
		if site.id=="food": return site
	return city_layout.sites[0]

func frame_storefront(site:Dictionary)->void:
	var outward:=Vector2(sin(site.angle),cos(site.angle))
	var along:=Vector2(outward.y,-outward.x)
	var front:Vector2=site.building+outward*(site.size.y*.5)
	var subject:=front+outward*1.8+along*.21
	var tripod:=front+outward*8.45-along*4.1
	frame_street_subject(subject,1.48,tripod,2.05)

func frame_street_subject(subject:Vector2,subject_height:float,tripod:Vector2,eye_height:float)->void:
	var eye:=Vector3(tripod.x,land.height_at(tripod.x,tripod.y)+eye_height,tripod.y)
	target=Vector3(subject.x,land.height_at(subject.x,subject.y)+subject_height,subject.y)
	var offset:=eye-target
	radius=offset.length()
	heading=atan2(offset.x,offset.z)
	elevation=asin(offset.y/radius)

func set_clean_view(enabled:bool)->void:
	clean_view=enabled
	controls.visible=not enabled
	if enabled: street_marker.hide()
	context_timer=0.

func street()->void:
	if watched>=0:
		var p:Vector3=townsfolk.resident_state(watched).position
		clear_activity()
		heading=0.
		target=p+Vector3(0,0,2.4)
		walk_at_focus()
		return
	clear_activity()
	stop_following()
	var starting=Vector3(0,0,65)
	match selection:
		1:
			if merchant == null:
				visit_frontage(city_layout.sites[0])
				return
			starting=Vector3(10.21,0,7.63)
		11:
			visit_frontage(bakery())
			return
		2: starting=Vector3(0,0,-13)
		3: starting=Vector3(land.river_x(-65)-36,0,-65)
		5: starting=Scenery.ground_point(land,Scenery.MILLET_PLOT+Vector2(0,9.5))
		7: starting=Vector3(-36,0,93)
		8: starting=Vector3(-14,0,62)
		9: starting=Vector3(8.3,0,2.8)
		DUSK_VIEW: starting=Vector3(0,0,54)
		RAIN_NIGHT_VIEW:
			visit_frontage(city_layout.sites[0])
			return
		12:
			var p:Vector2=land.watershed.sand_point()
			starting=Vector3(p.x,0.,p.y)
		13:
			var run:float=land.watershed.FALL_RUN-13.
			starting=Vector3(land.watershed.mouth_x+run,0.,land.watershed.stream_z(run)+land.watershed.width(run)+2.)
		HAWK_VIEW: starting = flock_focus() + Vector3(0,0,6)
		YARD_VIEW: starting = poultry.position + Vector3(0,0,4.2)
	heading=-PI/2 if selection in [3,13] else 0.
	start_walk(starting)

func select_sky(_mode:int) -> void:
	sky_watch = false
	refresh_camera()

func start_walk(point:Vector3)->void:
	if shutter_action.active:shutter_action.stop(self)
	if not on_foot: flight_elevation=clampf(asin(clampf(camera.basis.z.y,-1.,1.)),MapCamera.ORBIT_PITCH_MIN,MapCamera.ORBIT_PITCH_MAX) if chart.mode==0 else view_elevation
	if watched>=0: clear_activity()
	relocated.emit()
	sky_watch=false
	stop_following()
	walker.position=point
	walker.position.y=walk_height(point.x,point.z)
	elevation=.065
	on_foot=true
	inspection_height=EYE_HEIGHT
	view_inspection_height=EYE_HEIGHT
	camera_blend=0.
	clear_zoom_requests()
	if walker_body!=null: walker_body.visible=third_person
	refresh_camera()

func walk_at_focus(keep_focus:bool=false)->bool:
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=(walker.get_child(0) as CollisionShape3D).shape
	query.collision_mask=1
	query.exclude=[walker.get_rid()]
	for ring in (1 if keep_focus else 12):
		for i in (1 if ring==0 else 12):
			var d:=Vector2.from_angle(TAU*i/12.)*ring*1.8
			var p:=target+Vector3(d.x,0,d.y)
			p.y=walk_height(p.x,p.z)
			if under_water(p.x,p.z,p.y): continue
			query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.84)
			if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
				start_walk(p)
				return true
	if keep_focus: return false
	street()
	return true

func overview()->void:
	# Use the same view from the street, the national map and the view menu.
	select_view(4)

func under_water(x:float,z:float,height:float)->bool:
	if land.flood_depth(x,z,height)>.85 or land.watershed.deep_water(x,z,height): return true
	var axis:float=land.river_x(z)
	var width:float=42.*(1.-land.regional_weight(Vector2(axis,z)))
	return height< -1. and absf(x-axis)<width

func follow_camera_position(pivot:Vector3,desired:Vector3)->Vector3:
	if not is_inside_tree(): return desired
	var query:=PhysicsRayQueryParameters3D.create(pivot,desired)
	query.collision_mask=1
	query.exclude=[walker.get_rid()]
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return desired
	var pulled:Vector3=hit.position+(pivot-desired).normalized()*.22
	return pulled

func walk_height(x:float,z:float)->float:
	return land.street_height_at(x,z)

func refresh_camera(weight:float=1.)->void:
	if shutter_action.active and not on_foot:shutter_action.stop(self)
	if not on_foot and walker_body!=null: walker_body.hide()
	camera.near=.09
	if on_foot:
		var ground_height:=walker.position.y
		if view_inspection_height<EYE_HEIGHT:
			ground_height=land.street_height_at(walker.position.x,walker.position.z)
			camera.near=clampf(view_inspection_height*.12,.001,.09)
		if third_person and view_inspection_height>=EYE_HEIGHT:
			var back:=Vector3(sin(heading),0,cos(heading))
			var across:=Vector3(back.z,0.,-back.x)*.405
			var pivot:=Vector3(walker.position.x,ground_height+1.38,walker.position.z)
			var desired:=Vector3(walker.position.x,ground_height,walker.position.z)+Vector3.UP*(1.49+elevation*.85)+back*FOLLOW_DISTANCE+across
			camera.position=follow_camera_position(pivot,desired)
			camera.position.y=maxf(camera.position.y,walk_height(camera.position.x,camera.position.z)+.42)
			var space:=smoothstep(.75,2.5,camera.position.distance_to(pivot))
			camera.look_at(Vector3(walker.position.x,ground_height+1.125,walker.position.z)+across*space)
			if walker_body!=null:
				walker_body.show()
				if not walker_body.previous.is_finite():walker_body.rotation.y=heading
		else:
			if walker_body!=null:walker_body.visible=shutter_action.active
			camera.position=Vector3(walker.position.x,ground_height+view_inspection_height,walker.position.z)
			var tilt:=MapCamera.inspection_pitch(view_inspection_height,elevation)
			camera.look_at(camera.global_position+MapCamera.aim_direction(heading,tilt))
		if view_inspection_height<EYE_HEIGHT:
			map_scale.measure(camera,Vector3(walker.position.x,ground_height,walker.position.z),Vector2.ONE)
	else:
		view_target=view_target.lerp(target,weight)
		view_radius=MapCamera.ease_distance(view_radius,radius,weight)
		view_heading=lerp_angle(view_heading,heading,weight)
		view_elevation=lerpf(view_elevation,elevation,weight)
		var back:=Vector3(sin(view_heading),0,cos(view_heading))
		camera.position=view_target+(back*cos(view_elevation)+Vector3.UP*sin(view_elevation))*view_radius
		var eye_minimum:=1.35 if tracked_animal.is_empty() else .43
		if watched>=0 and watch_focus!=0:eye_minimum=.24
		camera.position.y=maxf(camera.position.y,walk_height(camera.position.x,camera.position.z)+eye_minimum)
		if is_instance_valid(following) and tracked_animal.is_empty():
			var ray := PhysicsRayQueryParameters3D.create(view_target,camera.position,1)
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				# At a courtyard corner a shortened camera arm may be right against
				# the subject. Look from the open side of the lane when possible.
				var safe_eye: Vector3 = hit.position + hit.normal * .13
				if safe_eye.distance_to(view_target) < view_radius*.65:
					for offset in [PI*.34,-PI*.34,PI*.65,-PI*.65,PI]:
						var yaw: float = view_heading + offset
						var arm := Vector3(sin(yaw)*cos(view_elevation),sin(view_elevation),cos(yaw)*cos(view_elevation))
						var alternative := view_target + arm*view_radius
						alternative.y = maxf(alternative.y,walk_height(alternative.x,alternative.z)+1.35)
						ray.to = alternative
						if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
							safe_eye = alternative
							view_heading = yaw
							heading = yaw
							break
				camera.position = safe_eye
		camera.look_at(view_target)
		map_scale.measure(camera,view_target,Vector2.ONE)
	if camera_blend>0.:
		camera.transform=camera.transform.interpolate_with(camera_from,smoothstep(0.,1.,camera_blend))
		camera.position.y=maxf(camera.position.y,walk_height(camera.position.x,camera.position.z)+MapCamera.MIN_ALTITUDE)
	chart.aim_camera()
	map_scale.visible=chart.mode==0 and (not on_foot or inspection_height<EYE_HEIGHT)
	instructions.text=("滚轮近看地表 · WASD 移动 · 右键转向" if on_foot and inspection_height<EYE_HEIGHT else (
		("WASD 行走 · Shift 跑动 · 第三人称跟随 · 右键环视 · T 切换镜头" if third_person else "WASD 行走 · Shift 跑动 · 滚轮向前近看、向后升空 · 右键环视 · T 第三人称") if on_foot else
		"滚轮缩放 · 左键平移 · 右键环视 · WASD 移动"))+" · F8/F10 隐藏界面 · Esc 暂停"
	instructions.text = instructions.text.replace("WASD",Preferences.movement_hint()).replace("Shift",Preferences.key_name("run"))
	instructions.text += " · 近处可点鸟兽"
	if households.village_world != null: instructions.text += "或村民"
	if watched>=0:
		instructions.text="跟随 · "+RESIDENT_FOCUS[watch_focus]+"　T 切换全身、手边、步态、眉眼 · 右键环视 · 滚轮缩放 · F8/F10 隐藏界面"
	if chart.mode>0: instructions.text=chart.caption()

func clear_zoom_requests()->void:
	walking_pending=false
	zoom_out_pending=false
	queued_close_height=EYE_HEIGHT

func walk_during_zoom()->void:
	var previous:=camera.transform
	var close_height:=queued_close_height
	target=view_target
	if not walk_at_focus(true):
		clear_zoom_requests()
		radius=5.
		return
	inspection_height=close_height
	camera_from=previous
	camera_blend=1.
	refresh_camera()

func zoom_limit()->float:
	return maxf(2300.,city_layout.bounds.size.y*1.5)

func zoom(inward:bool)->void:
	if on_foot:
		if inward or inspection_height<EYE_HEIGHT:
			inspection_height=MapCamera.step_height(inspection_height,inward)
			return
		camera_from=camera.transform
		camera_blend=1.
		target=walker.position+Vector3.UP*.3
		elevation=flight_elevation
		radius=5.
		on_foot=false
		if walker_body!=null: walker_body.hide()
		refresh_camera()
		return
	if walking_pending:
		if inward or queued_close_height<EYE_HEIGHT:
			queued_close_height=MapCamera.step_height(queued_close_height,inward)
			return
		walking_pending=false
	if inward:
		zoom_out_pending=false
		if watched>=0 and watch_focus!=0:
			radius=maxf(.68,radius*MapCamera.STEP)
		elif not tracked_animal.is_empty():
			radius=maxf(.45 if tracked_sparrow>=0 else 1.14,radius*MapCamera.STEP)
		elif radius<=5.1:
			walking_pending=view_radius>6.5
			if not walking_pending: walk_during_zoom()
		else: radius=maxf(5.,radius*MapCamera.STEP)
	else:
		var limit:=zoom_limit()
		if radius>=limit: zoom_out_pending=true
		else: radius=minf(limit,radius/MapCamera.STEP)

func _physics_process(dt:float)->void:
	if not is_visible_in_tree() or has_modal(): return
	var input=Preferences.movement()
	if shutter_action.active:
		if input.length_squared()>0.:shutter_action.stop(self)
		else:
			shutter_action.step(self,dt)
			return
	if input.length_squared()==0: return
	if watched>=0: clear_activity()
	sky_watch=false
	input=input.normalized()
	var dir=Vector3(input.x,0,input.y).rotated(Vector3.UP,heading)
	if on_foot:
		move_walker(dir,dt,Preferences.pressed("run"))
	else:
		translate_target(dir*dt*maxf(4.,radius*.42))
	if on_foot: refresh_camera()

func move_walker(dir:Vector3,dt:float,running:bool):
	const Space=preload("res://atlas/pedestrian_space.gd")
	if dt<=0.:return
	var old=walker.position
	var wanted=dir*(4.5 if running else WALK_SPEED)*view_inspection_height/EYE_HEIGHT*dt
	var nearby=Space.gather(households)
	nearby.append_array(Space.citizens(townsfolk,old,wanted))
	var vehicles=Space.traffic_space(old,wanted,traffic.parties)
	walker.velocity=Space.clip(old,wanted,nearby,vehicles)/dt
	walker.move_and_slide()
	# A wall can redirect the original slide into another pedestrian.
	var moved=walker.position-old
	if moved.distance_squared_to(Space.clip(old,moved,nearby,vehicles))>.000001:walker.position=old
	if not walk_bounds.has_point(Vector2(walker.position.x,walker.position.z)):
		crossed_boundary.emit(Vector2(walker.position.x,walker.position.z),true)
		return
	var bed:=walk_height(walker.position.x,walker.position.z)
	if under_water(walker.position.x,walker.position.z,bed):
		walker.position=old
	walker.position.y=walk_height(walker.position.x,walker.position.z)

func fill_animal_menu() -> void:
	var menu := animal_menu.get_popup()
	menu.clear()
	if not tracked_animal.is_empty():
		menu.add_item("结束跟看")
		menu.set_item_metadata(0,{})
	var life = nature.wildlife
	# Keep the list short enough to use during a chase. Field notes retain the full census.
	for group in [[life.animals,"鹿",.94,3.35,5],[life.wolves,"狼",.74,3.1,2],
			[life.pups,"幼狼",.74,2.0,4],[life.birds,"草甸鸟",0.,1.68,3]]:
		var shown := 0
		for i in group[0].size():
			var member:Dictionary = group[0][i]
			if not member.has("body") or not member.get("alive",true): continue
			var who := "%s %d 号" % [group[1], i+1]
			if group[1]=="鹿":
				who=life.Cervids.tracking_name(member,i)
			menu.add_item("%s　·　%s" % [who,member.activity])
			menu.set_item_metadata(menu.item_count-1,{"actor":weakref(member.body),"who":who,
				"animal":member,"height":group[2],"distance":group[3]*(life.Cervids.SCALE[life.cervid] if group[1]=="鹿" else 1.)})
			shown += 1
			if shown>=group[4]: break
	if life.avian!=null:
		var birds=life.avian
		menu.add_item("雀鹰　·　"+birds.hawk_activity)
		menu.set_item_metadata(menu.item_count-1,{"actor":weakref(birds.hawk.body),"who":"雀鹰",
			"animal":birds.hawk,"height":0.,"distance":1.20})
		var shown_sparrows:=0
		for i in birds.flock.size():
			var slot:Dictionary=birds.state.flock[i]
			if slot.lost>=0: continue
			var sparrow:Dictionary=birds.flock[i]
			var label:="树麻雀 %d 号" % (slot.id+1)
			menu.add_item(label+"　·　"+sparrow.activity)
			menu.set_item_metadata(menu.item_count-1,{"actor":weakref(sparrow.body),"who":label,
				"animal":sparrow,"height":0.,"distance":.59,"sparrow":slot.id})
			shown_sparrows+=1
			if shown_sparrows>=2: break

func follow_animal(index:int) -> void:
	clear_activity()
	clear_zoom_requests()
	sky_watch=false
	chart.set_mode(0)
	camera_blend=0.
	var entry:Dictionary = animal_menu.get_popup().get_item_metadata(index)
	if entry.has("sparrow") and not sparrow_present(entry.sparrow): return
	stop_following()
	if entry.is_empty(): return
	var actor:Node3D = entry.actor.get_ref()
	if not is_instance_valid(actor) or actor.is_queued_for_deletion(): return
	on_foot = false
	following = actor
	tracked_animal = entry.animal
	tracked_sparrow = entry.get("sparrow",-1)
	tracking_height = entry.height
	following_name = entry.who
	heading = actor.rotation.y + .42 if tracking_height>0. else .34
	if entry.who.begins_with("幼狼"): heading = PI-.39
	target = follow_position()
	elevation = .13
	radius = entry.distance
	camera.fov = 42.
	refresh_camera()

func follow_position() -> Vector3:
	if not tracked_animal.is_empty():
		var lift := tracking_height*following.scale.y
		if not tracked_animal.get("alive",true): lift = .22
		return to_local(following.global_position)+Vector3.UP*lift
	# Once someone reaches a doorway keep the observer on the street. A
	# tracking target inside the solid house would pull the camera through it.
	if following.get_meta("doorway",false):
		var closest := 4.6 * 4.6
		var entrance: Dictionary = {}
		for site: Dictionary in hearths.sites:
			var distance: float = following.position.distance_squared_to(site.door.origin)
			if distance < closest:
				entrance = site
				closest = distance
		if not entrance.is_empty():
			var door: Transform3D = entrance.door
			var facing: Vector3 = door.basis.z
			var back := Vector3(sin(heading),0,cos(heading))
			if facing.dot(back) < .35:
				heading = atan2(facing.x,facing.z)+.25
			return door * Vector3(0,1.05,1.05)
	return following.position + Vector3.UP*1.05

func fill_follow_menu() -> void:
	var popup := follow_menu.get_popup()
	popup.clear()
	if not following_name.is_empty():
		popup.add_item("停下脚步")
		popup.set_item_metadata(0,{})
	if households.village_world != null:
		for id in households.residents:
			var person: Dictionary = households.village_world.state.people[id]
			add_follow_option(popup,households.residents[id],person.name,person.activity)
	else:
		for row: Array in households.people:
			var who := "%s%s" % [street_area(row[1]),row[5]]
			if row[0].has_meta("family_member"): who = households.family_label(row[0])
			if row[0] == merchant: who += " · " + str(merchant_voice[0])
			add_follow_option(popup,row[0],who,"行走")
	for index in townsfolk.people.size():
		if not townsfolk.people[index][0].is_visible_in_tree(): continue
		var person: Dictionary = townsfolk.resident_state(index)
		popup.add_item("%s · %s　·　%s" % [person.name,person.role,person.action])
		popup.set_item_metadata(popup.item_count-1,{"resident":index})
	for actor: Node3D in traffic.parties.values():
		add_follow_option(popup,actor,actor.get_meta("who"),"赶路")
	if popup.item_count == 0:
		popup.add_item("这里暂时没有能跟看的行人")
		popup.set_item_disabled(0,true)

func add_follow_option(popup: PopupMenu, actor: Node3D, who: String, fallback: String) -> void:
	if not actor.is_visible_in_tree(): return
	popup.add_item("%s　·　%s" % [who,actor.get_meta("activity",fallback)])
	popup.set_item_metadata(popup.item_count-1,{"actor":weakref(actor),"name":who})

func choose_follow(index: int) -> void:
	clear_activity()
	clear_zoom_requests()
	sky_watch=false
	chart.set_mode(0)
	var entry: Dictionary = follow_menu.get_popup().get_item_metadata(index)
	stop_following()
	if entry.is_empty(): return
	if entry.has("resident"):
		observe_resident(entry.resident)
		return
	var actor = entry.actor.get_ref()
	if not is_instance_valid(actor) or not actor.is_visible_in_tree(): return
	following = actor
	following_name = entry.name
	on_foot = false
	target = actor.position + Vector3.UP * 1.05
	var side: Vector3 = (-actor.basis.z + actor.basis.x*.85).normalized()
	heading = atan2(side.x,side.z)
	radius = 5.8
	elevation = .23
	refresh_camera()

func sparrow_present(id:int) -> bool:
	var birds=nature.wildlife.avian
	return birds!=null and birds.live_slot(birds.state,id)>=0

func stop_following() -> void:
	tracked_sparrow = -1
	if not tracked_animal.is_empty():
		tracked_animal = {}
		camera.fov = 58.
	watching_pack = false
	arrived_note = ""
	following = null
	following_name = ""

func open_observation_menu() -> void:
	field_menu.show_popup()

func observation_focus() -> Vector3:
	return walker.position if on_foot else target

func field_prefix() -> String:
	return "district/%d/%s" % [field_seed, town_name]

func observed_animals(include_fallen := false) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	var wildlife = nature.wildlife
	for i in wildlife.animals.size():
		var deer: Dictionary = wildlife.animals[i]
		if not deer.alive and not include_fallen: continue
		# The original account of the gate deer can still be read at its old verge.
		if not deer.has("body") and i != 0: continue
		var home: Vector3 = deer.get("home",wildlife.FIRST_HOMES[0])
		var area := " · 门外草地" if home.x>0. else " · 林缘"
		var point: Vector3 = deer.body.position if deer.has("body") else wildlife.FIRST_HOMES[0]
		var record := Field.specimen(field_prefix(), "animal", "鹿", i, town_name + area, deer.activity, point)
		if not wildlife.population.is_empty():
			var animal: Dictionary = wildlife.population.animals[i]
			var last_day: int = wildlife.population.day if animal.alive else animal.died
			var days := maxi(0,last_day-int(animal.born))
			var age := "%d 日龄" % days if days < 360 else "%d 岁" % floori(days/360.)
			var sex := "雌" if animal.sex=="F" else "雄"
			var health := "患病" if animal.sick else ("饥瘦" if animal.get("condition",100)<65 else "健康")
			var condition := "%s · %s" % [health,deer.activity] if animal.alive else "已死 · %s" % animal.cause
			record.activity = "%s · %s%s · %s · %s" % [wildlife.Population.stage(wildlife.population,animal),sex,wildlife.Cervids.LABEL[wildlife.cervid],age,condition]
			if i >= wildlife.Population.RULES.deer.founders:
				var dam: Dictionary = wildlife.population.animals[animal.mother]
				var dam_scene: Dictionary = wildlife.animals[animal.mother]
				var gap := -1.
				if dam.alive and dam_scene.has("body") and animal.alive:
					gap = point.distance_to(dam_scene.body.position)
				record.birth_record = {"born":animal.born,"mother":animal.mother,"father":animal.father,
					"sex":sex,"stage":wildlife.Population.stage(wildlife.population,animal),"age":days,
					"died":animal.died,"cause":animal.cause,"dam_died":dam.died,"gap":gap,
					"activity":deer.activity,"sick":animal.sick}
		if i == 0:
			record.herd_town = town_name
			var local_tale: Array = preload("res://atlas/local_deer_stories.gd").TALES.get(town_name,[])
			if not local_tale.is_empty(): record.name = local_tale[0]
			elif town_name == "柳溪村": record.name = "缺口"
		if not deer.alive:
			if deer.has("body"):
				record.name = "倒地的鹿 · %d号" % (i+1)
			else:
				record.name = "%s的旧迹" % record.name if record.name != "" else "门外角鹿的旧迹"
		if town_name == "柳溪村" and i == 0: record.story_role = "deer"
		records.append(record)
	for i in wildlife.wolves.size():
		var wolf: Dictionary = wildlife.wolves[i]
		var action: String = wolf.activity
		records.append(Field.specimen(field_prefix(), "animal", "狼", i, town_name + " · 林缘", action, wolf.body.position))
	for i in wildlife.birds.size():
		var bird: Dictionary = wildlife.birds[i]
		records.append(Field.specimen(field_prefix(), "animal", "草甸鸟", i, town_name + " · 草甸", bird.activity, bird.body.position))
	for subject in records:
		var key := "%s/%d" % [subject.species,subject.index]
		subject.life_events = wildlife.history.entries.get(key,[]).duplicate(true)
	records.append_array(wildlife.avian_subjects(field_prefix(),town_name + " · 草甸篱边"))
	if poultry != null:
		records.append_array(poultry.subjects(field_prefix(),town_name + " · 何家鸡舍"))
	return records

func street_area(point: Vector3) -> String:
	if point.z > 300: return "南郊田庄"
	if point.z < -55: return "河堤"
	if point.z > 32: return "南街口"
	if point.z < -10: return "北街"
	return "市集"

func observed_people() -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	# The village register owns the named actors. Procedural street roles
	# only exist in places without that register.
	for i in households.people.size():
		var row: Array = households.people[i]
		var actor: Node3D = row[0]
		if not actor.is_visible_in_tree(): continue
		var role: String = row[5]
		var place := town_name + " · " + street_area(actor.position)
		var record := Field.specimen(field_prefix(), "person", role, i, place, actor.get_meta("activity", "在街上停留"), actor.position)
		record.name = "%s%s · %d号" % [street_area(row[1]), role, i + 1]
		if actor.has_meta("family_member"):
			record.name = households.family_label(actor)
		if actor == merchant:
			record.name = merchant_voice[0]
			record.market_town = town_name
			record.market_open = actor.get_meta("evening_stage","") == "duty"
			var local_offset := wrapf(local_hour - fposmod(world_hour,24.),-12.,12.)
			record.market_day = floori((world_hour+local_offset)/24.)
		records.append(record)
	return records

func case_subject(role: String) -> Dictionary:
	if town_name != "柳溪村": return {}
	if role == "deer":
		for deer in observed_animals(true):
			if deer.get("story_role","") == "deer": return deer
		return {}
	if role == "willow": return gate_tree_subject()
	return {}

func gate_tree_subject() -> Dictionary:
	var index: int = nature.gate_tree_index
	if index < 0: return {}
	var species: String = nature.gate_tree_species
	var point: Vector3 = nature.field_plants.plants[species][index]
	var site := "村口东侧" if town_name == "柳溪村" else ("南门东侧" if point.x>0 else "南门西侧")
	var tree := Field.specimen(field_prefix(),"plant",species,index,town_name + " · " + site,Field.plant_state(species,field_season),point)
	tree.gate_town = town_name
	tree.name = nature.GateStories.TALES[town_name][0]
	if town_name == "柳溪村": tree.story_role = "willow"
	return tree

func observation_subjects() -> Array[Dictionary]:
	var records := observed_animals(true)
	records.append_array(observed_people())
	var focus := observation_focus()
	var near_plants: Array[Dictionary] = nature.field_plants.nearby_plants(focus, Vector3.ZERO, field_prefix(), town_name + " · 近郊", field_season)
	for plant in near_plants:
		if plant.species == nature.gate_tree_species and plant.index == nature.gate_tree_index:
			records.append(gate_tree_subject())
		else:
			records.append(plant)
	records.append_array(farmsteads.nearby(focus,field_prefix(),field_season))
	for record in field_inventory.nearby_plants(focus,Vector3.ZERO,field_prefix()+"/field",town_name+" · 南郊田庄",field_season):
		Crop.annotate(record,farm)
		records.append(record)
	records.append_array(land.field_plants.nearby_plants(focus, Vector3.ZERO, field_prefix() + "/hills", town_name + " · 山林", field_season))
	return records

func focus_observation(subject: Dictionary) -> void:
	stop_following()
	on_foot = false
	var point := Field.position_of(subject)
	var tree: bool = subject.species in ["阔叶树", "松树", "柳树", "樟树", "榕树"]
	radius = 18.0 if tree else 6.5
	target = point + Vector3.UP * (3.2 if tree else 0.65)
	if subject.species in ["雀鹰","树麻雀","家鸡"]:
		radius = 2.1 if subject.species == "树麻雀" or subject.get("role","") == "雏鸡" else 3.
		target = point + Vector3.UP*.12
	elevation = 0.18
	refresh_camera()

func inspect_observation(subject: Dictionary) -> void:
	if subject.kind != "plant":
		var candidates := observed_people() if subject.kind == "person" else observed_animals(true)
		var current := Field.match_subject(candidates, subject.id)
		if current.is_empty(): return
		subject = current
	elif str(subject.id).begins_with(field_prefix()+"/field/"):
		var inv = field_inventory
		var state := farm
		if subject.has("plot_index"):
			var index: int = subject.plot_index
			if index < 0 or index >= farmsteads.plots.size(): return
			inv = farmsteads.plots[index].inventory
			state = farmsteads.plots[index].state
		if not inv.plants.has(subject.species): return
		Crop.annotate(subject,state)
		subject.plant_neighbour = inv.neighbour_note(subject.species,subject.index)
	else:
		subject.activity = Field.plant_state(subject.species, field_season)
		var plants = land.field_plants if str(subject.id).begins_with(field_prefix() + "/hills/") else nature.field_plants
		subject.plant_neighbour = plants.neighbour_note(subject.species, subject.index)
	focus_observation(subject)
	observation_requested.emit(subject)

func focus_resident(id: String) -> bool:
	if households.village_world == null: return false
	stop_following()
	households.animate(elapsed,local_hour)
	var actor = households.residents.get(id)
	if actor == null: return false
	on_foot = false
	target = actor.position + Vector3.UP * actor.scale.y
	var front: Vector3 = -actor.basis.z
	heading = atan2(front.x,front.z)
	elevation = .12
	radius = 4.6
	refresh_camera()
	households.animate(elapsed,local_hour)
	return true

func translate_target(delta:Vector3)->void:
	stop_following()
	target+=delta
	if not walk_bounds.has_point(Vector2(target.x,target.z)):
		crossed_boundary.emit(Vector2(target.x,target.z),false)
		return
	target.y=land.height_at(target.x,target.z)+2.5

func _unhandled_input(event:InputEvent)->void:
	if not is_visible_in_tree(): return
	if city_book.visible and event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed and not event.echo:
		city_book.hide()
		get_viewport().set_input_as_handled()
		return
	if has_modal(): return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_T and (on_foot or (watched>=0 and chart.mode==0)):
		if on_foot:toggle_third_person()
		else:cycle_resident_focus()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode==KEY_F10 or event.keycode==KEY_F8):
		set_clean_view(not clean_view)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_E and on_foot:
		speak_to_neighbor()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F and request_shutter():
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F and leisure.nearby_index()>=0:
		leisure.open_menu()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			click_origin = event.position
		else:
			if event.position.distance_to(click_origin) <= 5.0:
				var id: String = households.picked_resident(camera, event.position)
				if id != "":
					get_viewport().set_input_as_handled()
					resident_requested.emit(id)
				else:
					var subject := Field.pick_animal(camera, event.position, observed_animals(true), land)
					if not subject.is_empty():
						get_viewport().set_input_as_handled()
						inspect_observation(subject)
			click_origin = Vector2.INF
		return
	if event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed and not event.echo:
		if chart.mode>0:
			chart.choose(0)
		elif clean_view:
			set_clean_view(false)
		elif not following_name.is_empty():
			stop_following()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		if event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
			sky_watch=false
			if chart.mode>0:
				chart.drag(event.relative)
				chart.aim_camera()
			else:
				heading-=event.relative.x*MapCamera.LOOK_SENSITIVITY
				var pitch_delta:float=event.relative.y*MapCamera.LOOK_SENSITIVITY
				elevation=clampf(elevation-pitch_delta,-MapCamera.WALK_PITCH_LIMIT,MapCamera.WALK_PITCH_LIMIT) if on_foot else clampf(elevation+pitch_delta,MapCamera.ORBIT_PITCH_MIN,MapCamera.ORBIT_PITCH_MAX)
		elif (event.button_mask&MOUSE_BUTTON_MASK_LEFT) and not on_foot:
			if watched>=0: clear_activity()
			translate_target(MapCamera.ground_drag(camera,event.relative,view_radius))
		else: return
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]: return
		get_viewport().set_input_as_handled()
		frame_pack_zoom = false
		zoom(event.button_index==MOUSE_BUTTON_WHEEL_UP)
		return
	else: return
	if on_foot: refresh_camera()
	if is_inside_tree(): get_viewport().set_input_as_handled()

func speak_to_merchant() -> void:
	for person in observed_people():
		if person.has("market_town"):
			inspect_observation(person)
			return

func update_market_speech() -> void:
	var line_index := 0
	if is_instance_valid(merchant) and merchant.is_visible_in_tree():
		var near := following == merchant or ((on_foot or radius <= 22.) and observation_focus().distance_to(merchant.position) <= 10.)
		if near:
			match merchant.get_meta("evening_stage",""):
				"duty": line_index = 1
				"packing","homeward": line_index = 2
				"porch": line_index = 3
	if line_index != last_line:
		last_line = line_index
		vendor_greeting=elapsed if line_index==1 else -INF
		if line_index > 0:
			market_speech.text = "%s　「%s」" % [merchant_voice[0],merchant_voice[line_index]]
			line_until = elapsed + 7.
	market_row.visible = line_index > 0
	market_speech.visible = line_index > 0 and elapsed < line_until
	if flask_button != null: flask_button.visible = line_index == 1

func harvest_visuals():
	const Cuts=preload("res://atlas/cut_stalks.gd")
	if households.village_world!=null:
		if farm.stage!="ripe":return
		for worker in households.residents.values():
			if worker.high_detail and worker.field_tools!=null:
				Cuts.sweep(grain_rows,worker.field_tools,worker.near_body)
	elif not farmsteads.plots.is_empty():
		for r in households.street_evening.routines:
			if not r.has("assigned_plot") or not r.get("visual",{}).get("active",false):continue
			if r.assigned_plot<0 or r.visual.model.activity!="reap":continue
			Cuts.sweep(farmsteads.plots[r.assigned_plot].grain,r.row[0].get_meta("field_tool"),r.visual.model)

func hear_flask() -> void:
	if market_flask == null or not flask_button.is_visible_in_tree(): return
	var heard_reply := false
	for person in observed_people():
		if person.has("market_town") and market_journal != null:
			var note: Dictionary = market_journal.notes.get(person.id,{})
			heard_reply = not str(note.get("market_visit",{}).get("reply","")).is_empty()
			break
	stop_following()
	on_foot = false
	target = market_flask.focus_point()
	radius = 1.4
	heading = .26
	elevation = .18
	refresh_camera()
	vendor_greeting=-INF
	market_speech.text = market_flask.shake(heard_reply)
	line_until = elapsed + 7.
	market_speech.show()

func present(dt:float,weather:Dictionary,season_name:String,weather_name:String,hour:float=10.)->void:
	elapsed+=dt
	local_hour = hour
	households.street_evening.field_season = maxi(0, ["春","夏","秋","冬"].find(season_name))
	households.street_evening.field_weather = weather
	farmsteads.refresh(self,world_hour,households.street_evening.field_season)
	traffic.refresh(world_hour,walker.position if on_foot else Vector3.INF)
	if road_panel.visible and destination_picker.selected>=0 and quote_minute!=floori(world_hour*60.):
		refresh_quote()
		quote_minute = floori(world_hour*60.)
	dusk_button.text = "等到傍晚" if hour < 17.75 else "等到明日傍晚"
	households.visitor_eye=camera.global_position if on_foot and camera.current else Vector3.INF
	var speaking=last_line==1 and elapsed<line_until and is_finite(vendor_greeting)
	households.vendor_line=merchant_voice[1] if speaking else ""
	households.vendor_speaking=elapsed-vendor_greeting if speaking else INF
	households.animate(elapsed,hour)
	harvest_visuals()
	if market_flask != null: market_flask.present(merchant,flask_hand,dt)
	update_market_speech()
	var season_index := maxi(0, ["春","夏","秋","冬"].find(season_name))
	field_season = weather.get("foliage_season",season_index)
	for crew in traffic.parties.values():crew.exposure(season_index,weather)
	nature.wildlife.hour=hour
	nature.wildlife.history.hour = floori(world_hour)
	nature.animate(elapsed,dt,walker.position if on_foot else Vector3.INF)
	if poultry != null: poultry.present(dt,world_hour,hour)
	if watching_pack and not on_foot:
		var pack = nature.wildlife
		if not pack.quarry.is_empty():
			var lead: Vector3 = pack.wolves[0].body.position
			var prey: Vector3 = pack.quarry.body.position
			target = prey.lerp(lead,.45) + Vector3.UP*.8
			if frame_pack_zoom: radius = 4.7 + .73*prey.distance_to(lead)
		elif not pack.carcass.is_empty():
			target = pack.carcass.fallen_at + Vector3.UP*.48
			if frame_pack_zoom: radius = 4.5
		elif pack.pack_fullness>.55:
			target = pack.wolves[0].body.position.lerp(pack.wolves[1].body.position,.5) + Vector3.UP*.8
	if tracked_sparrow>=0 and not sparrow_present(tracked_sparrow):
		var lost:=following_name
		stop_following()
		arrived_note=lost+" 被雀鹰捕获"
		arrived_until=elapsed+5.
		target=flock_focus()
		radius=5.85
	if not following_name.is_empty():
		if is_instance_valid(following) and following.is_visible_in_tree() and not following.is_queued_for_deletion():
			target = follow_position()
			if not tracked_animal.is_empty():
				# Fast flight can cover an entire frame width during camera easing.
				# Track position directly while retaining the player's orbit and zoom.
				view_target = target
				camera.fov = 42.+14.*tracked_animal.rig.spread if tracking_height==0. else 42.
				refresh_camera(1.-exp(-15.*dt*Preferences.response))
		else:
			var inside := false
			if is_instance_valid(following):
				inside = following.get_meta("evening_stage","") == "inside"
				if households.village_world != null and "person_id" in following:
					inside = households.village_street.indoors.has(following.person_id)
			var who := following_name
			stop_following()
			if inside:
				arrived_note = "%s 已进屋" % who
				arrived_until = elapsed+5.
	hazards.tremor(camera,dt)
	var was_transitioning:=camera_blend>0. or view_inspection_height!=inspection_height
	var weight:=1.-exp(-15.*dt*Preferences.response)
	camera_blend=maxf(0.,camera_blend-dt*5.)
	view_inspection_height=MapCamera.ease_distance(view_inspection_height,inspection_height,weight)
	if absf(view_inspection_height-inspection_height)<.00005: view_inspection_height=inspection_height
	if was_transitioning or (tracked_animal.is_empty() and not on_foot and not (view_target.is_equal_approx(target) and is_equal_approx(view_radius,radius) and absf(angle_difference(view_heading,heading))<.00001 and is_equal_approx(view_elevation,elevation))):
		refresh_camera(weight)
	if walking_pending and view_radius<=6.5: walk_during_zoom()
	if zoom_out_pending and view_radius>=zoom_limit()*.95:
		zoom_out_pending=false
		zoomed_out.emit()
		return
	townsfolk.set_observer(walker.position if on_foot else view_target,0. if on_foot else view_radius,watched)
	townsfolk.foot_traffic.watch_walker(walker.position if on_foot else Vector3.INF,camera.position if third_person else Vector3.INF)
	if on_foot and elapsed<townsfolk.conversation_until:townsfolk.conversation_position=walker.position
	townsfolk.animate(elapsed,hour)
	leisure.update(dt,hour)
	update_activity(dt)
	var surface_wind: Vector2 = weather.get("surface_wind",weather.get("wind",Vector2.ZERO))
	hearths.present(dt,hour,camera.position,surface_wind)
	elapsed_climate+=dt
	if elapsed_climate>=.5:
		nature.set_climate(field_season,weather)
		land.set_woodland_season(field_season,weather)
		for field in farmsteads.plots if not farmsteads.plots.is_empty() else [{"material":grain_material}]:
			field.material.set_shader_parameter("plant_wind",surface_wind)
			field.material.set_shader_parameter("wet",weather.wetness)
			field.material.set_shader_parameter("snow",weather.snow)
		for material in exposed_surfaces:
			material.set_shader_parameter("snow",weather.snow)
			material.set_shader_parameter("wet",weather.wetness)
		if land.stream:
			var rainfall:float=weather.precip if weather.temp > 0.5 else 0.0
			var runoff:=clampf(weather.wetness*0.7+rainfall*0.3,0.0,1.0)
			land.stream.material_override.set_shader_parameter("runoff",runoff)
		elapsed_climate=0.
	land.ground_material.set_shader_parameter("snow",weather.snow)
	land.ground_material.set_shader_parameter("wet",weather.wetness)
	land.ground_material.set_shader_parameter("rain_rate",weather.precip if WorldWeather.precipitation_kind(weather)==2 else 0.)
	land.ground_material.set_shader_parameter("dry",1.-weather.humidity)
	land.weather_surfaces(weather.wetness,weather.snow)
	var heavens := weather if weather.has("sun_dir") else Almanac.sample(hour,34.0,103.0)
	chart.present(heavens)
	if chart.mode>0:
		chart.aim_camera()
		instructions.text = chart.caption()
	elif sky_watch:
		var direction:Vector3=heavens.sun_dir
		var subject:="太阳"
		if direction.y<.035:
			direction=heavens.moon_dir
			subject="月亮"
			if direction.y<.035 or direction.dot(heavens.sun_dir)>.998:
				var lat:float=heavens.latitude
				direction=Vector3(0,sin(lat),-cos(lat))
				subject="北天星空"
		heading=atan2(-direction.x,-direction.z)
		elevation=asin(clampf(direction.y,-1.,1.))-.085
		refresh_camera()
		instructions.text="正在观赏"+subject+"　·　右键自由环视　·　推演时辰可看天象变化"
	var altitude:=view_inspection_height if on_foot else maxf(0.,camera.position.y-walk_height(camera.position.x,camera.position.z))
	effects.drop_material.set_shader_parameter("aggregate",weather.get("snow_aggregate",0.))
	effects.present(dt,weather,camera,altitude)
	townsfolk.set_wind(effects.wind)
	townsfolk.set_wet(clampf(float(weather.get("wetness", weather.get("precip", 0.))), 0., 1.))
	flight_weather.set_column(dt,weather,0.)
	flight_weather.present(dt,camera,altitude,weather_origin,Vector2.ZERO,heavens,effects.wind,effects.flash)
	nature.set_wind(effects.wind)
	Almanac.illuminate(atmosphere,lamp,heavens,weather.cloud,effects.flash,effects.bolt_azimuth)
	if heavens.daylight<.42:
		atmosphere.ambient_light_energy=maxf(atmosphere.ambient_light_energy,.22)
		lamp.light_energy=maxf(lamp.light_energy,.28)
	# Human-scale cascades keep feet and posts anchored. Increase coverage for roof views.
	var field_view:=selection in [5,7,8,12,13,HAWK_VIEW,YARD_VIEW] and not sky_watch
	lamp.directional_shadow_max_distance=MeshLod.shadow_reach(view_radius,view_elevation,field_view,on_foot,not tracked_animal.is_empty())
	lamp.shadow_opacity=1.-.59*smoothstep(.48,.98,weather.cloud)
	atmosphere.ambient_light_energy*=lerpf(1.16,1.04,heavens.daylight)
	lamp.light_energy*=lerpf(1.05,1.16,heavens.daylight)
	oil_lamps.update(heavens.sun_dir.y,elapsed)
	shop_daylight.illuminate(camera.position,heavens,weather.cloud,weather.precip)
	street_details.illuminate(camera.position,heavens.daylight,hour,weather,field_season)
	land.water_material.set_shader_parameter("water_sun",heavens.sun_dir)
	land.water_material.set_shader_parameter("water_moon",heavens.moon_dir)
	land.water_material.set_shader_parameter("water_wind",effects.wind)
	land.water_material.set_shader_parameter("water_cloud",weather.cloud)
	land.water_material.set_shader_parameter("water_rain",weather.precip)
	var local_fog:float=.00009+.00085*weather.fog+.00023*weather.precip
	atmosphere.fog_density=local_fog/maxf(1.,view_radius/650.) if not on_foot else local_fog
	atmosphere.fog_sky_affect=.10
	atmosphere.fog_aerial_perspective=.27
	atmosphere.adjustment_enabled=true
	atmosphere.adjustment_saturation=1.03-weather.cloud*.09
	atmosphere.adjustment_contrast=1.07
	Almanac.present_air(atmosphere,weather,heavens.daylight,on_foot or radius<120.,altitude)
	MeshLod.present(self,on_foot or radius<180.,camera)
	lod_close=bool(get_meta("lod_close",false))
	if walker_body!=null and (third_person or shutter_action.active) and on_foot:
		walker_body.present(walker.velocity.length()>.05,dt,heading,walker.velocity.length()>2.4,traffic.parties)
		var walker_band:int=MeshLod.choose_band(camera.global_position.distance_to(walker_body.global_position),0)
		walker_body.set_lod(walker_band)
		if shutter_action.active:
			walker_body.walker_head.visible=third_person
			walker_body.gait.neck.visible=third_person
	if street_audio!=null:
		var walking:=on_foot and walker.velocity.length()>.05
		var market_near:=local_point().distance_to(Vector2(-82.,0.))<48. or selection in [1,RAIN_NIGHT_VIEW]
		street_audio.present(dt,walking,walker.velocity.length()>2.4,false,market_near,hour>=19. or hour<6.,1. if on_foot or radius<80. else .35)
	var mode=("地面步行" if inspection_height>=EYE_HEIGHT else "视高 "+MapCamera.altitude_text(view_inspection_height)) if on_foot else "%d 米视距" % roundi(radius)
	var time_label := "%02d:%02d" % [floori(hour),floori(fposmod(hour,1.)*60.)]
	var local_season := preload("res://atlas/seasonal_climate.gd").calendar_caption(season_name,weather)
	caption.text="%s · %s　　%s · %s · %s　%d°C　｜　%s" % [Places.LABELS[town_rank],town_name,weather.get("term_caption",season_name)+" · "+local_season,"地方时 "+time_label,weather_name,roundi(weather.temp),mode]
	caption.text += "　·　"+WorldWeather.wind_caption(effects.wind.length())
	if on_foot or radius<120.:caption.text+="　·　"+neighborhood(local_point())
	if selection==4 and not on_foot and tracked_animal.is_empty() and following==null:
		caption.text="%s · %s　｜　%s　｜　%s · %s" % [
			Places.LABELS[town_rank],town_name,CityLayout.extent_text(city_layout),time_label,weather_name]
	else:
		caption.text+="\n"+Census.caption(town_rank,hour,town_name)
	if crowd_field!=null: crowd_field.present(hour,camera,elapsed,effects.wind,clampf(float(weather.get("wetness", weather.get("precip", 0.))),0.,1.))
	if selection == HAWK_VIEW and tracked_animal.is_empty(): caption.text += "　" + nature.wildlife.avian_brief()
	if selection == YARD_VIEW and tracked_animal.is_empty(): caption.text += "　" + poultry.brief()
	if watching_pack:
		var wildlife = nature.wildlife
		var living: int = wildlife.animals.filter(func(deer: Dictionary): return deer.alive).size()
		caption.text += "　鹿群 %d 只　狼群 · %s" % [living,wildlife.pack_brief()]
		if not wildlife.pups.is_empty(): caption.text += "　窝中幼狼 %d 只" % wildlife.pups.size()
	if selection == 5 and tracked_animal.is_empty():
		caption.text += "　%s · %s" % ["水田" if farm.crop == "稻" else "旱田",Crop.describe(farmsteads.plots[farmsteads.displayed].state if not farmsteads.plots.is_empty() else farm)]
	if is_instance_valid(following):
		caption.text += "　%s · %s" % [following_name,tracked_animal.get("activity",following.get_meta("activity","行走"))]
	elif elapsed < arrived_until and arrived_note != "":
		caption.text += "　"+arrived_note
	caption.text += hazards.report_caption
	if selection==1 and tracked_animal.is_empty():
		if households.village_world != null:
			var staffed := false
			for id in households.residents:
				var p: Dictionary = households.village_world.state.people[id]
				if p.job == "摊主" and p.place == "market" and p.get("daily_action","work") == "work":
					staffed = true
					break
			caption.text += "　摊主当值" if staffed else "　摊位无人当值"
		else:
			caption.text += "　开市" if townsfolk.on_shift("摊主",hour) else "　收市"
