extends Node3D

const Preferences = preload("res://atlas/map_preferences.gd")

const Field = preload("res://atlas/field_observations.gd")
const Market = preload("res://atlas/market_stories.gd")
const Poultry = preload("res://atlas/village_poultry.gd")
const HAWK_VIEW := 11
const YARD_VIEW := 12
const MEADOW_EDGE := Vector3(-17.30,1.,64.25)

signal observation_requested(subject: Dictionary)
signal closed
signal resident_requested(person_id: String)
signal zoomed_out
signal crossed_boundary(offset:Vector2,walking:bool)
signal depart_requested(destination:String)
signal advance_requested
signal season_requested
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
const EYE_HEIGHT = 1.68
const WALK_SPEED = 1.45
var land=preload("res://atlas/district_land.gd").new()
var nature=preload("res://atlas/local_nature.gd").new()
var poultry: Poultry
var camera:=Camera3D.new()
var walker:=CharacterBody3D.new()
var townsfolk=preload("res://atlas/townsfolk.gd").new()
var lamp:=DirectionalLight3D.new()
var atmosphere:=Environment.new()
var dome:=MeshInstance3D.new()
var sky_surface:=ShaderMaterial.new()
var exposed_surfaces: Array[ShaderMaterial] = []
var rain:=CPUParticles3D.new()
var rain_material:=ShaderMaterial.new()
var last_kind:=-1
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
var on_foot:=false
var selection:=0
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
var dusk_button := Button.new()
var local_hour := 10.
signal dusk_requested
var town_name:=""
var town_rank:=Places.Rank.COUNTY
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
var instructions:=Label.new()
var viewpoint:=OptionButton.new()
var controls:=CanvasLayer.new()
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
	add_child(land)
	land.build(seed_value, altitude, name_value)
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
	architecture.build(self,seed_value,town_name,land,town_rank)
	exposed_surfaces=architecture.exposed_surfaces
	add_child(nature)
	nature.build(seed_value, name_value)
	add_child(farmsteads)
	if registry != null: farmsteads.build(self,registry,font)
	add_child(townsfolk)
	townsfolk.build(town_name,land,town_rank,village_world,architecture.village_doors,architecture.home_porches,farmsteads.workers,farmsteads.dependents)
	if Market.VOICES.has(town_name):
		for row in townsfolk.people:
			if row[5] == "摊主":
				merchant = row[0]
				merchant_voice = Market.VOICES[town_name]
				if town_name == "河津镇":
					market_flask = preload("res://atlas/market_flask.gd").new()
					add_child(market_flask)
					flask_hand = row[4][0]
				break
	add_child(hearths)
	hearths.build(architecture,townsfolk)
	add_child(traffic)
	if townsfolk.village_world != null:
		# Households share these five existing buildings with the village's public rooms.
		var houses := {"clinic":"du","inn":"song","tavern":"lin","gaming":"gao","entertainment":"he"}
		for site in architecture.village_doors:
			var sign := Label3D.new()
			sign.font = font
			sign.text = "%s · %s" % [village_world.state.households[houses[site]].name, village_world.state.places[site]]
			sign.font_size = 32
			sign.pixel_size = .013
			sign.modulate = Color("#ffe7b0")
			sign.outline_size = 6
			sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sign.visibility_range_end = 45.0
			var front: Transform3D = architecture.village_doors[site]
			sign.position = front * Vector3(0,2.60,-1.22)
			add_child(sign)
	make_bridge()
	add_child(lamp)
	lamp.light_color=Color("#fff0d4")
	lamp.rotation_degrees=Vector3(-35,-32,0)
	lamp.shadow_enabled=true
	lamp.directional_shadow_max_distance=230
	lamp.shadow_bias=.045
	var shell=SphereMesh.new()
	shell.radius=6400
	shell.height=12800
	shell.radial_segments=48
	shell.rings=24
	dome.mesh=shell
	sky_surface.shader=preload("res://atlas/district_sky.gdshader")
	sky_surface.set_shader_parameter("panorama",preload("res://atlas/surfaces/day_sky.hdr"))
	dome.material_override=sky_surface
	dome.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	atmosphere.background_mode=Environment.BG_COLOR
	atmosphere.background_color=Color("#b9c7c8")
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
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
	var drop=QuadMesh.new()
	rain_material.shader=preload("res://atlas/precipitation.gdshader")
	drop.material=rain_material
	rain.mesh=drop
	rain.amount=700
	rain.emitting=false
	rain.lifetime=2.3
	rain.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents=Vector3(8,2,9)
	rain.local_coords=false
	add_child(rain)
	build_ui(font)
	select_view(1)

func set_farm(value: Dictionary) -> void:
	var next := Crop.state(value)
	if next == farm: return
	farm = next
	if grain_rows: _apply_farm()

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
	townsfolk.street_evening.field_state = farm
	Crop.set_material(grain_material,farm)
	grain_material.set_shader_parameter("ditch_water",farm.channel)
	Crop.set_material(land.ground_material,farm)
	var mesh := Scenery.Farm.cereal_mesh(farm.crop == "稻")
	if grain_rows.multimesh.mesh != mesh: grain_rows.multimesh.mesh = mesh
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
	land.river_material.set_shader_parameter("flood",land.flood)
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
			select_view(9)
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

func make_bridge()->void:
	var z:=-65.
	var x:float=land.river_x(z)
	var bridge_mat=StandardMaterial3D.new()
	bridge_mat.albedo_color=Color("#90785e")
	var mesh=BoxMesh.new()
	var deck=MeshInstance3D.new()
	deck.mesh=mesh
	deck.material_override=bridge_mat
	deck.scale=Vector3(78,.45,5.4)
	deck.position=Vector3(x,-.15,z)
	add_child(deck)
	for i in range(-3,4):
		for sign_z in [-1,1]:
			var post=MeshInstance3D.new()
			post.mesh=mesh
			post.material_override=bridge_mat
			post.scale=Vector3(.32,5.1,.32)
			post.position=Vector3(x+i*10.,-1.6,z+2.65*sign_z)
			add_child(post)

func build_ui(font:Font)->void:
	add_child(controls)
	controls.add_child(map_scale)
	map_scale.font=font
	var panel=PanelContainer.new()
	panel.position=Vector2(16,14)
	var theme=Theme.new()
	theme.default_font=font
	theme.default_font_size=Preferences.font_size
	var background=StyleBoxFlat.new()
	background.bg_color=Color("#172d2de9")
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: background.set_content_margin(side,10)
	panel.theme=theme
	panel.add_theme_stylebox_override("panel",background)
	controls.add_child(panel)
	var rows=VBoxContainer.new()
	panel.add_child(rows)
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
	var places=["村口" if rural else "南门楼","村集" if town_rank==Places.Rank.VILLAGE else "市集",Places.LANDMARKS[town_rank],"河堤","聚落俯瞰","南郊田庄","郊野全景","林缘观兽","草甸观鸟"]
	places.append("河湾沙滩")
	if land.watershed.has_stream: places.append("山溪瀑布")
	for title in places: viewpoint.add_item(title)
	viewpoint.item_selected.connect(func(index: int): select_view(viewpoint.get_item_id(index)))
	var roads_button:=Button.new()
	roads_button.text="驿路"
	roads_button.pressed.connect(func(): road_panel.visible=not road_panel.visible)
	bar.add_child(roads_button)
	for info in [["街上步行",street],["俯瞰",overview],["推演 8 小时",advance_requested.emit],["换季",season_requested.emit],["返回全国",leave]]:
		var button=Button.new()
		button.text=info[0]
		if info[0]=="返回全国": return_button=button
		button.pressed.connect(info[1])
		bar.add_child(button)
	if townsfolk.village_world != null:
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
	dusk_button.text = "等到傍晚"
	dusk_button.tooltip_text = "让全村一同过到下午五时三刻"
	dusk_button.pressed.connect(dusk_requested.emit)
	field_row.add_child(dusk_button)
	field_row.add_child(instructions)
	instructions.add_theme_font_size_override("font_size",14)
	rows.add_child(road_panel)
	var route_bar:=HBoxContainer.new()
	road_panel.add_child(route_bar)
	route_bar.add_child(destination_picker)
	destination_picker.item_selected.connect(func(_id:int): refresh_quote())
	depart.text="启程"
	route_bar.add_child(depart)
	depart.pressed.connect(func(): depart_requested.emit(destination_picker.get_item_text(destination_picker.selected)))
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

func leave()->void:
	closed.emit()

func select_view(i:int)->void:
	stop_following()
	selection=i
	watching_pack = i == 7
	frame_pack_zoom = watching_pack
	viewpoint.select(viewpoint.get_item_index(i))
	on_foot=false
	match i:
		0:
			target=Vector3(0,5.4,41)
			radius=39.
			heading=-.22
			elevation=.185
		1:
			target=Vector3(8.,1.4,4.1)
			radius=15.
			heading=1.35
			elevation=.18
		2:
			target=Vector3(0,4,-34)
			radius=28.
			heading=.38
			elevation=.26
		3:
			target=Vector3(land.river_x(-65),0,-65)
			radius=95.
			heading=1.1
			elevation=.29
		4:
			target=Vector3(0,2,0)
			radius=230.
			heading=.49
			elevation=.78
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
			var p:Vector2=land.watershed.sand_point()
			target=Vector3(p.x,land.height_at(p.x,p.y),p.y)
			radius=57.
			heading=-.57
			elevation=.39
		10:
			var x:float=land.watershed.mouth_x+land.watershed.FALL_RUN
			target=Vector3(x,land.watershed.water_y(land.watershed.FALL_RUN),land.watershed.stream_z(land.watershed.FALL_RUN))
			radius=32.
			heading=-1.2
			elevation=.25
		HAWK_VIEW:
			target = MEADOW_EDGE
			radius = 5.85
			heading = -.18
			elevation = .29
		YARD_VIEW:
			target = poultry.position + Vector3.UP*.58
			radius = 7.5
			heading = .82
			elevation = .30
	refresh_camera()

func street()->void:
	stop_following()
	var starting=Vector3(0,0,65)
	match selection:
		1: starting=Vector3(14,0,5)
		2: starting=Vector3(0,0,-13)
		3: starting=Vector3(land.river_x(-65)-36,0,-65)
		5: starting=Scenery.ground_point(land,Scenery.MILLET_PLOT+Vector2(0,9.5))
		7: starting=Vector3(-36,0,93)
		8: starting=Vector3(-14,0,62)
		9:
			var p:Vector2=land.watershed.sand_point()
			starting=Vector3(p.x,0.,p.y)
		10:
			var run:float=land.watershed.FALL_RUN-13.
			starting=Vector3(land.watershed.mouth_x+run,0.,land.watershed.stream_z(run)+land.watershed.width(run)+2.)
		HAWK_VIEW: starting = MEADOW_EDGE + Vector3(0,0,6)
		YARD_VIEW: starting = poultry.position + Vector3(0,0,4.2)
	heading=-PI/2 if selection in [3,10] else 0.
	start_walk(starting)

func start_walk(point:Vector3)->void:
	stop_following()
	walker.position=point
	walker.position.y=walk_height(point.x,point.z)
	elevation=.065
	on_foot=true
	refresh_camera()

func walk_at_focus()->void:
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=(walker.get_child(0) as CollisionShape3D).shape
	query.collision_mask=1
	query.exclude=[walker.get_rid()]
	for ring in 12:
		for i in (1 if ring==0 else 12):
			var d:=Vector2.from_angle(TAU*i/12.)*ring*1.8
			var p:=target+Vector3(d.x,0,d.y)
			p.y=walk_height(p.x,p.z)
			if p.y< -1. or land.flood_depth(p.x,p.z,p.y)>.85 or land.watershed.deep_water(p.x,p.z,p.y): continue
			query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.84)
			if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
				start_walk(p)
				return
	street()

func overview()->void:
	stop_following()
	if on_foot:
		target=walker.position+Vector3.UP*3.
		elevation=.54
		radius=65.
		on_foot=false
		refresh_camera()
	else: select_view(4)

func walk_height(x:float,z:float)->float:
	var bed:float=land.height_at(x,z)
	if absf(z+65.)<2.65 and absf(x-land.river_x(-65.))<39.:
		return maxf(.08,bed)
	return bed

func refresh_camera(weight:float=1.)->void:
	var back=Vector3(sin(heading),0,cos(heading))
	if on_foot:
		camera.position=walker.position+Vector3.UP*EYE_HEIGHT
		camera.look_at(camera.global_position-back*cos(elevation)+Vector3.UP*sin(elevation))
	else:
		view_target=view_target.lerp(target,weight)
		view_radius=lerpf(view_radius,radius,weight)
		view_heading=lerp_angle(view_heading,heading,weight)
		view_elevation=lerpf(view_elevation,elevation,weight)
		back=Vector3(sin(view_heading),0,cos(view_heading))
		camera.position=view_target+(back*cos(view_elevation)+Vector3.UP*sin(view_elevation))*view_radius
		camera.position.y=maxf(camera.position.y,walk_height(camera.position.x,camera.position.z)+1.35)
		if is_instance_valid(following):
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
	map_scale.visible=not on_foot
	instructions.text="步行 · 视线 1.68 米　 %s 行走 / %s 跑动 / 右键环视 / Esc 返回" % [Preferences.movement_hint(), Preferences.key_name("run")] if on_foot else "滚轮缩放 · 左键平移 · 右键环视 · %s 移动 · Esc 返回" % Preferences.movement_hint()
	instructions.text += " · 近处可点鸟兽"
	if townsfolk.village_world != null: instructions.text += "或村民"

func _physics_process(dt:float)->void:
	if not is_visible_in_tree(): return
	var input=Preferences.movement()
	if input.length_squared()==0: return
	input=input.normalized()
	var dir=Vector3(input.x,0,input.y).rotated(Vector3.UP,heading)
	if on_foot:
		var old=walker.position
		walker.velocity=dir*(4.5 if Preferences.pressed("run") else WALK_SPEED)
		walker.move_and_slide()
		if abs(walker.position.x)>land.LIMIT or abs(walker.position.z)>land.LIMIT:
			crossed_boundary.emit(Vector2(walker.position.x,walker.position.z),true)
			return
		var bed:=walk_height(walker.position.x,walker.position.z)
		if bed < -1. or land.flood_depth(walker.position.x,walker.position.z,bed)>.85 or land.watershed.deep_water(walker.position.x,walker.position.z,bed):
			walker.position=old
		walker.position.y=walk_height(walker.position.x,walker.position.z)
	else:
		translate_target(dir*dt*maxf(4.,radius*.42))
	if on_foot: refresh_camera()

func follow_position() -> Vector3:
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
	if townsfolk.village_world != null:
		for id in townsfolk.residents:
			var person: Dictionary = townsfolk.village_world.state.people[id]
			add_follow_option(popup,townsfolk.residents[id],person.name,person.activity)
	else:
		for row: Array in townsfolk.people:
			var who := "%s%s" % [street_area(row[1]),row[5]]
			if row[0].has_meta("family_member"): who = townsfolk.family_label(row[0])
			if row[0] == merchant: who += " · " + str(merchant_voice[0])
			add_follow_option(popup,row[0],who,"行走")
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
	var entry: Dictionary = follow_menu.get_popup().get_item_metadata(index)
	stop_following()
	if entry.is_empty(): return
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

func stop_following() -> void:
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
			var health := "患病" if animal.sick else "健康"
			var condition := "%s · %s" % [health,deer.activity] if animal.alive else "已死 · %s" % animal.cause
			record.activity = "%s · %s鹿 · %s · %s" % [wildlife.Population.stage(wildlife.population,animal),sex,age,condition]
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
	if poultry != null:
		records.append_array(wildlife.avian_subjects(field_prefix(),town_name + " · 草甸篱边"))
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
	for i in townsfolk.people.size():
		var row: Array = townsfolk.people[i]
		var actor: Node3D = row[0]
		if not actor.is_visible_in_tree(): continue
		var role: String = row[5]
		var place := town_name + " · " + street_area(actor.position)
		var record := Field.specimen(field_prefix(), "person", role, i, place, actor.get_meta("activity", "在街上停留"), actor.position)
		record.name = "%s%s · %d号" % [street_area(row[1]), role, i + 1]
		if actor.has_meta("family_member"):
			record.name = townsfolk.family_label(actor)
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
	if townsfolk.village_world == null: return false
	stop_following()
	townsfolk.animate(elapsed,local_hour)
	var actor = townsfolk.residents.get(id)
	if actor == null: return false
	on_foot = false
	target = actor.position + Vector3.UP * actor.scale.y
	var front: Vector3 = -actor.basis.z
	heading = atan2(front.x,front.z)
	elevation = .12
	radius = 4.6
	refresh_camera()
	townsfolk.animate(elapsed,local_hour)
	return true

func translate_target(delta:Vector3)->void:
	stop_following()
	target+=delta
	if absf(target.x)>land.LIMIT or absf(target.z)>land.LIMIT:
		crossed_boundary.emit(Vector2(target.x,target.z),false)
		return
	target.y=land.height_at(target.x,target.z)+2.5

func _unhandled_input(event:InputEvent)->void:
	if not is_visible_in_tree(): return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			click_origin = event.position
		else:
			if event.position.distance_to(click_origin) <= 5.0:
				var id: String = townsfolk.picked_resident(camera, event.position)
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
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if not following_name.is_empty():
			stop_following()
			return
		leave()
		return
	if event is InputEventMouseMotion:
		if event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
			heading-=event.relative.x*.004
			elevation=clampf(elevation+event.relative.y*(.004 if not on_foot else -.004),-.75 if on_foot else .06,1.45)
		elif (event.button_mask&MOUSE_BUTTON_MASK_LEFT) and not on_foot:
			translate_target(Vector3(-event.relative.x,0,-event.relative.y).rotated(Vector3.UP,heading)*radius*.0014)
		else: return
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP and not on_foot:
			frame_pack_zoom = false
			if radius<=5.1: walk_at_focus()
			else: radius=maxf(5.,radius*.82)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			frame_pack_zoom = false
			if on_foot: overview()
			elif radius>=2300.:
				get_viewport().set_input_as_handled()
				zoomed_out.emit()
				return
			else: radius=minf(2300.,radius/.82)
		else: return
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
		if line_index > 0:
			market_speech.text = "%s　「%s」" % [merchant_voice[0],merchant_voice[line_index]]
			line_until = elapsed + 7.
	market_row.visible = line_index > 0
	market_speech.visible = line_index > 0 and elapsed < line_until
	if flask_button != null: flask_button.visible = line_index == 1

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
	market_speech.text = market_flask.shake(heard_reply)
	line_until = elapsed + 7.
	market_speech.show()

func present(dt:float,weather:Dictionary,season_name:String,weather_name:String,hour:float=10.)->void:
	elapsed+=dt
	local_hour = hour
	townsfolk.street_evening.field_season = maxi(0, ["春","夏","秋","冬"].find(season_name))
	townsfolk.street_evening.field_weather = weather
	farmsteads.refresh(self,world_hour,townsfolk.street_evening.field_season)
	traffic.refresh(world_hour)
	if road_panel.visible and destination_picker.selected>=0 and quote_minute!=floori(world_hour*60.):
		refresh_quote()
		quote_minute = floori(world_hour*60.)
	dusk_button.text = "等到傍晚" if hour < 17.75 else "等到明日傍晚"
	townsfolk.animate(elapsed,hour)
	if market_flask != null: market_flask.present(merchant,flask_hand,dt)
	update_market_speech()
	if not following_name.is_empty():
		if is_instance_valid(following) and following.is_visible_in_tree():
			target = follow_position()
		else:
			var inside := false
			if is_instance_valid(following):
				inside = following.get_meta("evening_stage","") == "inside"
				if townsfolk.village_world != null and "person_id" in following:
					inside = townsfolk.village_street.indoors.has(following.person_id)
			var who := following_name
			stop_following()
			if inside:
				arrived_note = "%s 已进屋" % who
				arrived_until = elapsed+5.
	hazards.tremor(camera,dt)
	if not on_foot and not (view_target.is_equal_approx(target) and is_equal_approx(view_radius,radius) and absf(angle_difference(view_heading,heading))<.00001 and is_equal_approx(view_elevation,elevation)):
		refresh_camera(1.-exp(-15.*dt*Preferences.response))
	var season_index := maxi(0, ["春","夏","秋","冬"].find(season_name))
	field_season = weather.get("foliage_season",season_index)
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
			if frame_pack_zoom: radius = 6.6 + .82*prey.distance_to(lead)
		elif not pack.carcass.is_empty():
			target = pack.carcass.fallen_at + Vector3.UP*.48
			if frame_pack_zoom: radius = 6.6
		elif pack.pack_fullness>.55:
			target = pack.wolves[0].body.position.lerp(pack.wolves[1].body.position,.5) + Vector3.UP*.8
	hearths.present(dt,hour,camera.position,weather.wind)
	elapsed_climate+=dt
	if elapsed_climate>=.5:
		nature.set_climate(field_season,weather)
		land.set_woodland_season(field_season)
		grain_material.set_shader_parameter("wet",weather.wetness)
		grain_material.set_shader_parameter("snow",weather.snow)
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
	land.ground_material.set_shader_parameter("rain_rate",weather.precip if weather.kind==2 else 0.)
	land.ground_material.set_shader_parameter("dry",1.-weather.humidity)
	var daylight:=smoothstep(-.14,.28,cos((hour-12.)*TAU/24.))
	lamp.light_energy=lerpf(.12,lerpf(1.12,.58,weather.cloud),daylight)
	var low_sun := smoothstep(15.8,17.4,hour)*(1.-smoothstep(17.9,19.2,hour))
	lamp.light_color=Color("#8daacb").lerp(Color("#fff0d4").lerp(Color("#ffb371"),low_sun),daylight)
	lamp.rotation_degrees.x = lerpf(-35.,-15.,low_sun)
	atmosphere.ambient_light_energy=lerpf(.29,.53,daylight)
	atmosphere.fog_light_color=Color("#3a4d60").lerp(Color("#b2c0c6"),daylight)
	sky_surface.set_shader_parameter("daylight",daylight)
	atmosphere.fog_density=.00047+.0019*weather.fog+.00035*weather.precip
	sky_surface.set_shader_parameter("overcast",weather.cloud)
	dome.position=camera.position
	atmosphere.fog_sky_affect=.15
	atmosphere.adjustment_enabled=true
	atmosphere.adjustment_saturation=1.-weather.cloud*.16
	rain.position=camera.position+Vector3.UP*5.-camera.global_basis.z*3.
	var snowy=weather.kind==4
	if last_kind!=weather.kind:
		last_kind=weather.kind
		rain.mesh.size=Vector2(.024,.027) if snowy else Vector2(.011,.20)
		rain.gravity=Vector3(0,-1.5 if snowy else -11.,0)
		rain.initial_velocity_min=.6 if snowy else 6.
		rain.initial_velocity_max=1.4 if snowy else 8.
		rain_material.set_shader_parameter("snow",snowy)
		rain.restart()
	rain.emitting=(snowy or weather.kind==2) and (on_foot or radius<200.)
	rain.direction=Vector3(weather.wind.x*.055,-1,weather.wind.y*.055).normalized()
	rain_material.set_shader_parameter("aggregate",weather.get("snow_aggregate",0.))
	rain_material.set_shader_parameter("opacity",clampf(.22+weather.precip*.45,.22,.68))
	var mode="地面步行" if on_foot else "%d 米视距" % roundi(radius)
	var time_label := "%02d:%02d" % [floori(hour),floori(fposmod(hour,1.)*60.)]
	var local_season := preload("res://atlas/seasonal_climate.gd").calendar_caption(season_name,weather)
	caption.text="%s · %s　　%s · %s · %s　%d°C　｜　%s" % [Places.LABELS[town_rank],town_name,local_season,"地方时 "+time_label,weather_name,roundi(weather.temp),mode]
	if selection == HAWK_VIEW: caption.text += "　" + nature.wildlife.avian_brief()
	if selection == YARD_VIEW: caption.text += "　" + poultry.brief()
	if watching_pack:
		var wildlife = nature.wildlife
		var living: int = wildlife.animals.filter(func(deer: Dictionary): return deer.alive).size()
		caption.text += "　鹿群 %d 只　林缘的狼 · %s" % [living,wildlife.wolves[0].activity]
	if selection == 5:
		caption.text += "　%s · %s" % ["水田" if farm.crop == "稻" else "旱田",Crop.describe(farmsteads.plots[farmsteads.displayed].state if not farmsteads.plots.is_empty() else farm)]
	if is_instance_valid(following):
		caption.text += "　%s · %s" % [following_name,following.get_meta("activity","行走")]
	elif elapsed < arrived_until and arrived_note != "":
		caption.text += "　"+arrived_note
	caption.text += hazards.report_caption
	if selection==1:
		if townsfolk.village_world != null:
			var staffed := false
			for id in townsfolk.residents:
				var p: Dictionary = townsfolk.village_world.state.people[id]
				if p.job == "摊主" and p.place == "market" and p.get("daily_action","work") == "work":
					staffed = true
					break
			caption.text += "　摊主当值" if staffed else "　摊位无人当值"
		else:
			caption.text += "　开市" if townsfolk.on_shift("摊主",hour) else "　收市"





