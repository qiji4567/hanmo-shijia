extends Node3D

signal closed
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
const FOLLOW_DISTANCE = 3.55
var land=preload("res://atlas/district_land.gd").new()
var nature=preload("res://atlas/local_nature.gd").new()
var camera:=Camera3D.new()
var walker:=CharacterBody3D.new()
var walker_body:Node3D
var third_person:=false
var person_button:Button
var townsfolk=preload("res://atlas/townsfolk.gd").new()
var lamp:=DirectionalLight3D.new()
var oil_lamps=preload("res://atlas/oil_lamps.gd").new()
var atmosphere:=Environment.new()
var effects = preload("res://atlas/ground_weather.gd").new()
var street_audio:Node
var slice_detail:Node3D
var crowd_field:Node3D
var lod_close:=false
var flight_weather = preload("res://atlas/flight_weather.gd").new()
var weather_origin := Vector2.ZERO
var rain:CPUParticles3D = effects.rain
var elapsed_climate:=1.
var heading:=0.
var elevation:=.22
var radius:=72.
var target:=Vector3(0,6,40)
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
var elapsed:=0.
var town_name:=""
var town_rank:=Places.Rank.COUNTY
var city_layout:Dictionary
var city_book=preload("res://atlas/city_register.gd").new()
var leisure=preload("res://atlas/city_leisure.gd").new()
var walk_bounds:=Rect2()
var context_text:=Label.new()
var speak_button:=Button.new()
var stop_button:=Button.new()
var street_marker:=Label3D.new()
var nearby_resident:=-1
var watched:=-1
var guide:=PackedVector2Array()
var guide_index:=0
var guide_name:=""
var dialogue:=""
var dialogue_until:=0.
var context_timer:=0.
var caption:=Label.new()
var instructions:=Label.new()
var viewpoint:=OptionButton.new()
var controls:=CanvasLayer.new()
var clean_view:=false
var wardrobe=preload("res://atlas/wardrobe_panel.gd").new()
var cloth_market=preload("res://atlas/cloth_market.gd").new()
var return_button:Button
var map_scale=preload("res://atlas/scale_bar.gd").new()
var last_report:Dictionary={}
var road_book
var road_panel:=VBoxContainer.new()
var destination_picker:=OptionButton.new()
var quote_label:=Label.new()
var receipt_label:=Label.new()
var road_kind:=-1
var road_day:=-1
var depart:=Button.new()

func build(name_value:String,seed_value:int,altitude:float,font:Font,rank:int=-1)->void:
	town_name=name_value
	town_rank=Places.tier(name_value) if rank < 0 else rank
	city_layout=CityLayout.make(town_rank, Places.fortified(town_name))
	add_child(land)
	land.build(seed_value,altitude,city_layout)
	walk_bounds=Rect2(-land.LIMIT,-land.LIMIT,2.*land.LIMIT,2.*land.LIMIT).merge(city_layout.bounds.grow(160.))
	preload("res://atlas/city_architecture.gd").new().build(self,seed_value,town_name,land,town_rank,city_layout)
	slice_detail=SliceDetail.new()
	add_child(slice_detail)
	slice_detail.build(city_layout,land,town_name,town_rank)
	effects.roofs=land.weather_roofs
	preload("res://atlas/shop_cabinets.gd").furnish(self,land,city_layout.sites)
	preload("res://atlas/shop_joinery.gd").new().furnish(self,land,city_layout.sites)
	add_child(nature)
	nature.build(seed_value,land)
	add_child(townsfolk)
	townsfolk.build(town_name,land,town_rank,seed_value,city_layout)
	crowd_field=CrowdField.new()
	add_child(crowd_field)
	crowd_field.build(city_layout,land,town_rank,seed_value)
	add_child(oil_lamps)
	oil_lamps.build(city_layout,land)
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
	theme.default_font_size=16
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
	rows.add_child(caption)
	var bar=HBoxContainer.new()
	rows.add_child(bar)
	bar.add_child(viewpoint)
	var rural:=town_rank<Places.Rank.COUNTY
	var places=["村口" if rural else "南门楼","村集" if town_rank==Places.Rank.VILLAGE else "市集",Places.LANDMARKS[town_rank],"河堤","聚落俯瞰" if rural else "全城俯瞰","南郊田庄","郊野全景","林缘观兽","草甸观鸟","布摊与织机","郊外观天"]
	places.append("饼肆街景")
	places.append("南门黄昏" if not rural else "村口黄昏")
	places.append("雨夜市集" if town_rank>Places.Rank.VILLAGE else "雨夜村集")
	for title in places: viewpoint.add_item(title)
	viewpoint.item_selected.connect(select_view)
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
	controls.add_child(wardrobe)
	wardrobe.setup(bar,townsfolk,font)
	controls.add_child(cloth_market)
	cloth_market.setup(bar,town_name,font)
	cloth_market.wardrobe_requested.connect(wardrobe.open)
	bar.add_child(Almanac.menu(term_requested.emit,season_requested.emit))
	for info in [["街上步行",street],["俯瞰",overview],["推演 8 小时",advance_requested.emit],["返回全国",leave]]:
		var button=Button.new()
		button.text=info[0]
		if info[0]=="返回全国": return_button=button
		button.pressed.connect(info[1])
		bar.add_child(button)
	person_button=Button.new()
	person_button.text="第三人称"
	person_button.pressed.connect(toggle_third_person)
	bar.add_child(person_button)
	rows.add_child(instructions)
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
	road_panel.hide()
	rows.add_child(receipt_label)
	receipt_label.hide()

func setup_roads(book,kind:int,day:int,receipt:String)->void:
	road_book=book
	for place in book.neighbors[town_name]:
		destination_picker.add_item(place)
	depart.disabled=destination_picker.item_count == 0
	if depart.disabled: quote_label.text="此地暂无驿路"
	set_road_conditions(kind,day)
	var stock:int=book.received.get(town_name,0)
	receipt_label.text=receipt if receipt!="" else ("本地共收乡货 %d 批" % stock if stock>0 else "")
	receipt_label.visible=receipt_label.text!=""

func set_road_conditions(kind:int,day:int)->void:
	if kind==road_kind and day==road_day: return
	road_kind=kind
	road_day=day
	refresh_quote()

func refresh_quote()->void:
	if not road_book or destination_picker.selected<0: return
	var info:Dictionary=road_book.quote(town_name,destination_picker.get_item_text(destination_picker.selected),road_kind,road_day)
	quote_label.text="约 %d 公里 · %s · 行程 %d 小时" % [info.km,["晴","多云","雨","雾","雪"][road_kind],info.hours]
	if info.cargo!="": quote_label.text+="　随行乡货　%s 1 批" % info.cargo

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
	guide.clear()
	guide_name=""
	watched=-1
	nearby_resident=-1
	dialogue=""
	street_marker.hide()
	context_text.hide()
	stop_button.hide()
	speak_button.hide()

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
	clear_activity()
	var p:Dictionary=townsfolk.resident_state(index)
	if p.is_empty():return
	watched=index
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
		target=seen.position+Vector3.UP*1.1
	context_timer-=dt
	if context_timer>0:return
	context_timer=.32
	var text:=""
	if on_foot: find_neighbor()
	else: nearby_resident=-1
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
	clear_activity()
	chart.set_mode(0)
	selection=i
	sky_watch=false
	viewpoint.select(i)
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
			frame_storefront(city_layout.sites[0])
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
			var middle:Vector2=city_layout.bounds.get_center()
			target=Vector3(middle.x,land.height_at(middle.x,middle.y)+2.,middle.y)
			radius=maxf(230.,city_layout.bounds.size.y*1.32)
			heading=.12
			elevation=1.02
		5:
			target=Vector3(-31,land.height_at(-31,392)+2.,392)
			radius=84.
			heading=-.3
			elevation=.34
		6:
			target=Vector3(0,12,0)
			radius=1640.
			heading=-.35
			elevation=.63
		7:
			target=Vector3(-37,1,85)
			radius=16.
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
			selection=12
			viewpoint.select(12)
			frame_dusk_gate()
			slice_requested.emit("dusk")
			return
		13:
			selection=13
			viewpoint.select(13)
			frame_storefront(city_layout.sites[0])
			refresh_camera()
			slice_requested.emit("rain_night")
			return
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
	chart.set_mode(0)
	sky_watch=false
	on_foot=false
	camera_blend=0.
	clear_zoom_requests()
	if kind=="dusk":
		selection=12
		viewpoint.select(12)
		frame_dusk_gate()
	else:
		selection=13
		viewpoint.select(13)
		frame_storefront(city_layout.sites[0])
		refresh_camera()

func toggle_third_person()->void:
	third_person=not third_person
	if person_button!=null:
		person_button.text="第一人称" if third_person else "第三人称"
	if walker_body!=null:
		walker_body.visible=third_person and on_foot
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
	var starting=Vector3(0,0,65)
	match selection:
		1:
			visit_frontage(city_layout.sites[0])
			return
		11:
			visit_frontage(bakery())
			return
		2: starting=Vector3(0,0,-13)
		3: starting=Vector3(land.river_x(-65)-36,0,-65)
		5: starting=Vector3(-31,0,392)
		7: starting=Vector3(-36,0,93)
		8: starting=Vector3(-14,0,62)
		9: starting=Vector3(8.3,0,2.8)
		12: starting=Vector3(0,0,54)
		13:
			visit_frontage(city_layout.sites[0])
			return
	heading=-PI/2 if selection==3 else 0.
	start_walk(starting)

func select_sky(_mode:int) -> void:
	sky_watch = false
	refresh_camera()

func start_walk(point:Vector3)->void:
	if not on_foot: flight_elevation=clampf(asin(clampf(camera.basis.z.y,-1.,1.)),MapCamera.ORBIT_PITCH_MIN,MapCamera.ORBIT_PITCH_MAX) if chart.mode==0 else view_elevation
	if watched>=0: clear_activity()
	relocated.emit()
	sky_watch=false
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
	clear_activity()
	sky_watch=false
	chart.set_mode(0)
	if on_foot:
		target=walker.position+Vector3.UP*3.
		elevation=.54
		radius=65.
		on_foot=false
		if walker_body!=null: walker_body.hide()
		refresh_camera()
	else: select_view(4)

func under_water(x:float,z:float,height:float)->bool:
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
	var bed:float=land.height_at(x,z)
	if absf(z+65.)<2.65 and absf(x-land.river_x(-65.))<39.:
		return maxf(.08,bed)
	return bed

func refresh_camera(weight:float=1.)->void:
	camera.near=.09
	if on_foot:
		var ground_height:=walker.position.y
		if view_inspection_height<EYE_HEIGHT:
			ground_height=land.street_height_at(walker.position.x,walker.position.z)
			camera.near=clampf(view_inspection_height*.12,.001,.09)
		if third_person and view_inspection_height>=EYE_HEIGHT:
			var back:=Vector3(sin(heading),0,cos(heading))
			var pivot:=Vector3(walker.position.x,ground_height+1.38,walker.position.z)
			var desired:=Vector3(walker.position.x,ground_height,walker.position.z)+Vector3.UP*(1.52+elevation*.85)+back*FOLLOW_DISTANCE
			camera.position=follow_camera_position(pivot,desired)
			camera.position.y=maxf(camera.position.y,walk_height(camera.position.x,camera.position.z)+.42)
			camera.look_at(Vector3(walker.position.x,ground_height+1.22,walker.position.z))
			if walker_body!=null:
				walker_body.show()
				walker_body.present(walker.velocity.length()>.05,0.016,heading,walker.velocity.length()>2.4)
		else:
			if walker_body!=null: walker_body.hide()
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
		camera.position.y=maxf(camera.position.y,walk_height(camera.position.x,camera.position.z)+1.35)
		camera.look_at(view_target)
		map_scale.measure(camera,view_target,Vector2.ONE)
	if camera_blend>0.:
		camera.transform=camera.transform.interpolate_with(camera_from,smoothstep(0.,1.,camera_blend))
		camera.position.y=maxf(camera.position.y,walk_height(camera.position.x,camera.position.z)+MapCamera.MIN_ALTITUDE)
	chart.aim_camera()
	map_scale.visible=chart.mode==0 and (not on_foot or inspection_height<EYE_HEIGHT)
	instructions.text=("滚轮近看地表 · WASD 移动 · 右键转向" if on_foot and inspection_height<EYE_HEIGHT else (
		("WASD 行走 · Shift 跑动 · 第三人称跟随 · 右键环视 · T 切换镜头" if third_person else "WASD 行走 · Shift 跑动 · 滚轮向前近看、向后升空 · 右键环视 · T 第三人称") if on_foot else
		"滚轮缩放 · 左键平移 · 右键环视 · WASD 移动"))+" · F10 隐藏界面 · Esc 暂停"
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
		if radius<=5.1:
			walking_pending=view_radius>6.5
			if not walking_pending: walk_during_zoom()
		else: radius=maxf(5.,radius*MapCamera.STEP)
	else:
		var limit:=zoom_limit()
		if radius>=limit: zoom_out_pending=true
		else: radius=minf(limit,radius/MapCamera.STEP)

func _physics_process(dt:float)->void:
	if not is_visible_in_tree() or has_modal(): return
	var input=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	if input.length_squared()==0: return
	if watched>=0: clear_activity()
	sky_watch=false
	input=input.normalized()
	var dir=Vector3(input.x,0,input.y).rotated(Vector3.UP,heading)
	if on_foot:
		var old=walker.position
		walker.velocity=dir*(4.5 if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED)*view_inspection_height/EYE_HEIGHT
		walker.move_and_slide()
		if not walk_bounds.has_point(Vector2(walker.position.x,walker.position.z)):
			crossed_boundary.emit(Vector2(walker.position.x,walker.position.z),true)
			return
		if under_water(walker.position.x,walker.position.z,walk_height(walker.position.x,walker.position.z)):
			walker.position=old
		walker.position.y=walk_height(walker.position.x,walker.position.z)
	else:
		translate_target(dir*dt*maxf(4.,radius*.42))
	if on_foot: refresh_camera()

func translate_target(delta:Vector3)->void:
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
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_T and on_foot:
		toggle_third_person()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F10:
		set_clean_view(not clean_view)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_E and on_foot:
		speak_to_neighbor()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F and leisure.nearby_index()>=0:
		leisure.open_menu()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed and not event.echo:
		if chart.mode>0:
			chart.choose(0)
		elif clean_view and not on_foot:
			set_clean_view(false)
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
		zoom(event.button_index==MOUSE_BUTTON_WHEEL_UP)
		return
	else: return
	if on_foot: refresh_camera()
	if is_inside_tree(): get_viewport().set_input_as_handled()

func present(dt:float,weather:Dictionary,season_name:String,weather_name:String,hour:float=10.)->void:
	elapsed+=dt
	var was_transitioning:=camera_blend>0. or view_inspection_height!=inspection_height
	var weight:=1.-exp(-15.*dt)
	camera_blend=maxf(0.,camera_blend-dt*5.)
	view_inspection_height=MapCamera.ease_distance(view_inspection_height,inspection_height,weight)
	if absf(view_inspection_height-inspection_height)<.00005: view_inspection_height=inspection_height
	if was_transitioning or (not on_foot and not (view_target.is_equal_approx(target) and is_equal_approx(view_radius,radius) and absf(angle_difference(view_heading,heading))<.00001 and is_equal_approx(view_elevation,elevation))):
		refresh_camera(weight)
	if walking_pending and view_radius<=6.5: walk_during_zoom()
	if zoom_out_pending and view_radius>=zoom_limit()*.95:
		zoom_out_pending=false
		zoomed_out.emit()
		return
	nature.wildlife.hour=hour
	nature.animate(elapsed,dt)
	townsfolk.set_observer(walker.position if on_foot else view_target,0. if on_foot else view_radius,watched)
	townsfolk.animate(elapsed,hour)
	leisure.update(dt,hour)
	update_activity(dt)
	elapsed_climate+=dt
	if elapsed_climate>=.5:
		var season_index:=["春","夏","秋","冬"].find(season_name)
		nature.set_climate(season_index,weather)
		land.set_woodland_season(season_index)
		elapsed_climate=0.
	land.ground_material.set_shader_parameter("snow",weather.snow)
	land.ground_material.set_shader_parameter("wet",weather.wetness)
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
	lamp.directional_shadow_max_distance=145. if on_foot else clampf(140.+view_radius*.94,160.,1250.)
	lamp.shadow_opacity=1.-.59*smoothstep(.48,.98,weather.cloud)
	atmosphere.ambient_light_energy*=lerpf(1.16,1.04,heavens.daylight)
	lamp.light_energy*=lerpf(1.05,1.16,heavens.daylight)
	oil_lamps.update(heavens.sun_dir.y,elapsed)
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
	if walker_body!=null and third_person and on_foot:
		walker_body.present(walker.velocity.length()>.05,dt,heading,walker.velocity.length()>2.4)
		var walker_band:int=MeshLod.choose_band(camera.global_position.distance_to(walker_body.global_position),0)
		walker_body.set_lod(walker_band)
	if street_audio!=null:
		var walking:=on_foot and walker.velocity.length()>.05
		var market_near:=local_point().distance_to(Vector2(-82.,0.))<48. or selection in [1,13]
		street_audio.present(dt,walking,walker.velocity.length()>2.4,false,market_near,hour>=19. or hour<6.,1. if on_foot or radius<80. else .35)
	var mode=("地面步行" if inspection_height>=EYE_HEIGHT else "视高 "+MapCamera.altitude_text(view_inspection_height)) if on_foot else "%d 米视距" % roundi(radius)
	caption.text="%s · %s　　%s · %02d 时 · %s　%d°C　｜　%s" % [Places.LABELS[town_rank],town_name,weather.get("term_caption",season_name),floori(hour),weather_name,roundi(weather.temp),mode]
	caption.text += "　·　"+WorldWeather.wind_caption(effects.wind.length())
	if on_foot or radius<120.:caption.text+="　·　"+neighborhood(local_point())
	caption.text+="　·　"+Census.caption(town_rank,hour,town_name)
	if crowd_field!=null: crowd_field.present(hour,camera,elapsed,effects.wind,clampf(float(weather.get("wetness", weather.get("precip", 0.))),0.,1.))
	if selection==1:
		caption.text+="　开市" if townsfolk.on_shift("摊主",hour) else "　收市"





