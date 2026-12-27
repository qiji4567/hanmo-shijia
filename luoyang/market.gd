extends Node3D

signal return_requested
const Places=preload("res://atlas/settlement_catalog.gd")
# Used only when the market is launched as the main scene.
static var next_stop: String = ""
var town="洛阳"
var rank=6
var climate="中原"
var place_seed=0
var street_title="雨后东市"
var hamlet=false
var portrait_mode:=false
var shop_count=0
var route=[]
var dry=false
var daylight=false
var season=0

func setup(town_name:String,tier:int,seed_value:int,weather:Dictionary={},quarter:=0):
	town=town_name
	rank=clampi(tier,0,6)
	hamlet=rank<=2
	place_seed=posmod(town.hash()+seed_value*119,10009)
	season=quarter
	if weather.get("kind",0)==4: season=3
	var lat=34.
	var lon=112.
	for row in Places.CITIES:
		if row[0]==town:
			lat=row[2]
			lon=row[1]
	if lon<105. and lat>34.: climate="河西"
	elif lat>37.: climate="北地"
	elif town in ["成都","梓潼","竹里村","锦水乡","汉中","武都"]: climate="巴蜀"
	elif lat<31.9 or town in ["江浦镇","建业"]: climate="南地"
	dry=climate in ["河西","北地"]
	daylight=hamlet or dry
	street_title=["村巷","乡里","镇集","县街","郡市","州城长街","雨后东市"][rank]

const Person=preload("person.gd")
const ROOT = "res://luoyang/"
const MODELS = preload("market.glb")
const SURFACE = preload("surface.gdshader")
const SHADES = {"wood":["rough_wood",.83,0], "tile":["grey_roof_tiles",.74,0],
	"plaster":["clay_plaster",.74,0],"brick":["castle_brick_01",.89,0],"bark":["bark_willow",1.,0],
	"thatch":["thatch_roof_angled",.88,0],"ridge":["",0.,8],"skin":["",0.,6],"pot":["clay_plaster",.49,3],"cloth":["",0.,5],"paper":["",0.,1],"light":["",0.,2],"leaf":["",0.,4]}
var bank := {}
var materials := {}
var cam := Camera3D.new()
var reflected := Camera3D.new()
var mirror := SubViewport.new()
var walkers := []
var leaves := []
var merchants := []
var time := 0.
var frame := 0
var touring := false
var tour_time := 0.
var bench:=OS.has_environment("HANMO_BENCH")
var start_usec:=0
var shot := OS.get_environment("HANMO_CAPTURE")
var poses = [
	[Vector3(-.09,1.41,10.68),.117,-.019,57.],
	[Vector3(.17,1.54,7.96),.075,0.38,56.],
	[Vector3(-.36,1.61,-13.25),.237,-.031,62.],
	[Vector3(.42,1.42,-.37),.03,-.61,59.]]
var sign_font := SystemFont.new()
var shade := ShaderMaterial.new()
var glow := QuadMesh.new()

func _ready():
	if get_tree().current_scene == self:
		var target = next_stop if not next_stop.is_empty() else OS.get_environment("HANMO_PLACE")
		next_stop = ""
		if target.is_empty(): target = "洛阳"
		setup(target, Places.tier(target), 190)
		get_window().title = "汉末世家　" + Places.display_name(town) + "　·　" + street_title
	sign_font.font_names=["Xingkai SC","STXingkai","Kaiti SC","Songti SC"]
	var models=MODELS.instantiate()
	for item in models.get_children():
		bank[item.name]=item.mesh
		for i in item.mesh.get_surface_count():
			var key=item.mesh.surface_get_material(i).resource_name
			if not materials.has(key):
				var mat:=ShaderMaterial.new()
				mat.shader=SURFACE
				var params=SHADES.get(key,["",0.,0])
				if params[0]!="": mat.set_shader_parameter("detail",load(ROOT+params[0]+"_Diffuse.jpg"))
				if key=="leaf": mat.set_shader_parameter("detail",preload("res://atlas/oak_bough.png"))
				mat.set_shader_parameter("strength",params[1])
				mat.set_shader_parameter("kind",params[2])
				mat.set_shader_parameter("daylight",daylight)
				mat.set_shader_parameter("arid",dry)
				mat.set_shader_parameter("village",hamlet)
				mat.set_shader_parameter("roof_hue",float(place_seed%11)*.023)
				mat.set_shader_parameter("autumn",season==2 or dry or town=="洛阳")
				mat.set_shader_parameter("south",climate=="南地")
				materials[key]=mat
	models.free()

	add_child(cam)
	cam.current=true
	cam.near=.047
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var sky_mat:=ShaderMaterial.new()
	sky_mat.shader=preload("sky.gdshader")
	sky_mat.set_shader_parameter("daylight",daylight)
	sky_mat.set_shader_parameter("sky_map",preload("qwantani_sunset_puresky_hdri.hdr"))
	env.sky.sky_material=sky_mat
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d4dbff")
	env.ambient_light_energy=.64 if daylight else .48
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-39 if daylight else -23,142 if daylight else 161,0)
	sun.light_color=Color("ffd79b")
	sun.light_energy=1.78 if daylight else 1.33
	sun.shadow_bias=.032
	sun.shadow_normal_bias=.94
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=45.
	add_child(sun)
	cam.environment=env
	reflected.environment=env
	mirror.size=Vector2i(672,420)
	add_child(mirror)
	mirror.add_child(reflected)
	reflected.cull_mask=1
	reflected.current=true
	mirror.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var road:=MeshInstance3D.new()
	road.layers=2
	var plane:=PlaneMesh.new()
	plane.size=Vector2(460,460)
	road.mesh=plane
	var mat:=ShaderMaterial.new()
	mat.shader=preload("road.gdshader")
	mat.set_shader_parameter("stones",preload("cobblestone_pavement_Diffuse.jpg"))
	mat.set_shader_parameter("normals",preload("cobblestone_pavement_nor_gl.jpg"))
	mat.set_shader_parameter("rough",preload("cobblestone_pavement_Rough.jpg"))
	mat.set_shader_parameter("heightmap",preload("cobblestone_pavement_Displacement.jpg"))
	mat.set_shader_parameter("mirror",mirror.get_texture())
	mat.set_shader_parameter("soil",preload("res://atlas/surfaces/brown_mud_dry.jpg"))
	mat.set_shader_parameter("grass",preload("res://atlas/surfaces/aerial_grass_rock.jpg"))
	mat.set_shader_parameter("rural",hamlet)
	mat.set_shader_parameter("dry",dry)

	road.material_override=mat
	add_child(road)
	glow.size=Vector2.ONE*3.3
	var halo:=ShaderMaterial.new()
	halo.shader=preload("halo.gdshader")
	glow.material=halo
	shade.shader=preload("shade.gdshader")
	populate()
	view(clampi(int(OS.get_environment("HANMO_VIEW")),0,3))
	touring="--tour" in OS.get_cmdline_user_args()
	if not daylight:
		for side in [-1,1]:
			for j in range(6):
				var light=OmniLight3D.new()
				light.position=Vector3(side*3.4,2.36,12.-8.*j+2.68)
				light.light_color=Color("ffae62")
				light.light_energy=1.37
				light.omni_range=5.
				light.distance_fade_enabled=true
				light.distance_fade_begin=10.
				light.distance_fade_length=5.
				add_child(light)
	if shot.is_empty() and not touring and not "--reel" in OS.get_cmdline_user_args(): hints()
	if OS.has_environment("HANMO_FACE"):
		portrait_mode=true
		var model=walkers[int(OS.get_environment("HANMO_FACE"))][0]
		cam.position=model.position+Vector3(.23,1.57,1.93)
		cam.look_at(model.position+Vector3(0,1.44,1.09))
		cam.fov=44.

func hints():
	var ui:=CanvasLayer.new()
	add_child(ui)
	var panel:=PanelContainer.new()
	ui.add_child(panel)
	var bg:=StyleBoxFlat.new()
	bg.bg_color=Color(.045,.035,.031,.74)
	bg.set_content_margin_all(12.)
	bg.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel",bg)
	var text:=Label.new()
	text.text=town+" · "+street_title+"　　WASD 步行　右键环视　1–4 取景　P 漫游　Esc 退出"
	if get_tree().current_scene == self:
		text.text += "　← → 换地点"
	text.add_theme_color_override("font_color",Color("ffe6bd"))
	panel.add_child(text)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE,24)
	var fade=create_tween()
	fade.tween_interval(5.)
	fade.tween_property(panel,"modulate:a",0.,.8)
	fade.tween_callback(ui.queue_free)

func view(idx:int):
	var cfg=poses[idx]
	cam.position=cfg[0]
	cam.rotation=Vector3(cfg[1],cfg[2],0)
	cam.fov=cfg[3]

func place(key:String,where:Vector3,angle:=0.,parent:Node3D=self) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=bank[key]
	for i in node.mesh.get_surface_count():
		node.set_surface_override_material(i,materials[node.mesh.surface_get_material(i).resource_name])
	node.rotation.y=angle
	node.position=where
	parent.add_child(node)
	return node

func lamp(p:Vector3):
	if daylight:return
	var flare:=MeshInstance3D.new()
	flare.mesh=glow
	flare.position=p
	add_child(flare)

func signboard(p:Vector3,word:String,angle:float,w:float,h:float,c:String):
	var board:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=Vector3(w,h,.065)
	board.mesh=box
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color=Color(c)
	board.material_override=paint
	board.position=p
	board.rotation.y=angle
	add_child(board)
	var label:=Label3D.new()
	board.add_child(label)
	label.font=sign_font
	label.text=word
	label.font_size=144
	label.pixel_size=minf(h*.78/144.,w*.87/(144.*len(word)))
	label.modulate=Color("ffd498")
	label.outline_size=2
	label.position.z=.039

func populate():
	if hamlet: return build_hamlet()
	var arch=place("Gate" if rank>=5 else "Watch",Vector3(0,0,-33.2))
	arch.scale=Vector3(1.09,1.12 if rank==6 else (1. if rank in [4,5] else .93),1.)
	place("Shop0",Vector3(0,0,-49))
	place("Shop2",Vector3(0,0,37),PI)
	place("Watch" if rank<6 else "Gate",Vector3(0,0,21.5),PI)
	signboard(Vector3(0,(5. if rank>=5 else 4.17)*arch.scale.y,-29.71),"雒  陽" if town=="洛阳" else town,0,3.15,.87,"331f19")
	place("Ridges",Vector3.ZERO)
	var rng=RandomNumberGenerator.new()
	rng.seed=place_seed
	for side in [-1,1]:
		lamp(Vector3(2.43*side,4.02,-29.52))
		if dry: place("Fence",Vector3(side*3.54,0,-10.96),PI*.5)
		if climate=="南地" or climate=="巴蜀":
			for k in [0,1,3]:
				var bush=place("Tree",Vector3(side*4.98,0.,7.87-8.*k),side*k)
				bush.scale=Vector3(.92,1.31,.84)
		if rank==3 and side<0: place("Arch",Vector3(0.,0.,-15.3))
	for side in [-1,1]:
		for j in range(6):
			var z=12.-8.*j
			var s=(j+(1 if side==1 else 0))%3
			if rank<6: s=2 if rng.randf()<(5.-rank)*.22 else rng.randi_range(0,2)
			var a=-side*PI*.5
			var building=place("Shop"+str(s),Vector3(side*5.45,0,z),a)
			if rank<6: building.scale.y=1.+rng.randf_range(-.026,.079)
			shop_count+=1
			# The banner and plaque share a shop name. The last number picks
			# the counter (fruit, earthenware, silk) or -1 for a storefront.
			var shops=[["綢 緞",2],["酒 肆",-1],["陶 坊",1],["布 莊",2],["客 舍",-1],["陶 器",1],
				["藥 鋪",-1],["布 莊",2],["果 行",0],["酒 肆",-1],["綢 緞",2],["果 肆",0]]
			var entry=shops[j+(6 if side>0 else 0)]
			if rank<6:
				var stock={"巴蜀":["蜀 錦","漆 器","果 行"],"北地":["皮 貨","陶 作","棗 行"],"河西":["氈 布","陶 甕","葡 萄"],"南地":["綢 緞","瓷 器","柑 橘"],"中原":["布 莊","陶 坊","果 行"]}[climate]
				var n=rng.randi_range(0,2)
				entry=[stock[n],[2,1,0][n]] if s!=1 else ["逆 旅" if j%2 else "酒 肆",-1]
			route.append([s,entry[0]])
			var word=entry[0]
			signboard(Vector3(side*4.31,3.12,z),word,a,2.24,.57,"381e16")
			for k in [-1,1]:
				lamp(Vector3(side*3.91,2.41,z+k*2.93))
				if s!=2: lamp(Vector3(side*3.86,5.69,z+k*2.93))
			if entry[1]>=0:
				place("Stall"+str(entry[1]),Vector3(side*3.36,0,z),a)
			elif j in [1,3,4]:
				place("Cart",Vector3(side*2.96,0,z-.47),.16*side)
			if entry[1]>=0:
				var keeper=person(Vector3(side*4.41,.27,z-.34),1+j%4,0)
				keeper[0].rotation.y=a
				merchants.append(keeper)
			if ((j==0 and side==-1) or (j==3 and side==1) or (j==4 and side==-1) or (climate=="南地" and j==2)) and not dry:
				var tree=place("Tree",Vector3(side*3.38,0,z-3.82),j*1.73)
				tree.scale=Vector3(.83,1.,1.)*(.91-j*.06)
				tree.rotation.y=0. if side>0 else PI
			if (side<0 and j in [1,3,5]) or (side>0 and j in [1,2,4]):
				var sign_z=z+1.78 if side==-1 else z-1.91
				var flag=place("Flag"+str((j+2+int(side>0))%3),Vector3(3.16*side,0,sign_z))
				flag.scale.x=-side
				var label:=Label3D.new()
				add_child(label)
				label.font=sign_font
				label.text="舍" if word=="逆 旅" else word.left(1)
				label.font_size=196
				label.pixel_size=.0033
				label.modulate=Color("ffe6a4")
				label.outline_size=2
				label.position=Vector3(2.676*side,3.373,sign_z+.04)
				label.double_sided=true
			shade_at(Vector3(side*3.54,.016,z),Vector2(4.,6.))

	for k in range(6):
		place("Litter",Vector3(0,0,12.-k*8.),PI*(k%2))
	for i in range(4+rank):
		var dir=1 if i%2 else -1
		var x=dir*(.84+float((i+place_seed)%3)*.331)
		person(Vector3(x,0,-26.+fmod(i*8.16+5.+(place_seed%8 if rank!=6 else 0),40.)),(i*3+i/5+(place_seed if rank!=6 else 0))%5,dir)

	var rnd:=RandomNumberGenerator.new()
	rnd.seed=190
	var leaf:=QuadMesh.new()
	leaf.size=Vector2(.076,.041)
	var gold:=StandardMaterial3D.new()
	gold.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.cull_mode=BaseMaterial3D.CULL_DISABLED
	gold.albedo_color=Color("d7993e")
	leaf.material=gold
	for i in range(62):
		var particle:=MeshInstance3D.new()
		particle.mesh=leaf
		add_child(particle)
		leaves.append([particle,rnd.randf_range(-3.9,3.9),rnd.randf_range(-26.,12.),rnd.randf()*10.,rnd.randf_range(.54,1.15)])

func build_hamlet():
	var random=RandomNumberGenerator.new()
	random.seed=place_seed
	var ridges=place("Ridges",Vector3.ZERO,random.randf_range(0.,TAU))
	ridges.scale.y=1.45 if climate in ["巴蜀","南地"] else .83
	for end in [-1,1]:
		var pos=Vector3(0,0,-30. if end<0 else 19.)
		place("Arch",pos,0 if end<0 else PI)
		signboard(pos+Vector3(0,3.9,-end*.22),town,0 if end<0 else PI,3.2,.72,"412616")
		for i in range(4):
			place("House"+str(i%2),Vector3((i-1.5)*8.,0.,pos.z+end*(11.+i)),0 if end<0 else PI)
	for side in [-1,1]:
		for k in range(6):
			var z=12.-k*8.
			var angle=-side*PI/2.
			var bazaar=(k==1 and side>0) or (k==2 and side<0 and rank>=1) or (k in [0,3] and rank==2)
			var kind=2 if bazaar else int(random.randf()<.22+.26*rank)
			var x=5.45 if bazaar else random.randf_range(6.3,9.75)
			place("House"+str(kind),Vector3(side*x,0,z),angle+random.randf_range(-.058,.058))
			route.append([kind,snappedf(x,.1)])
			shop_count+=1
			if bazaar:
				place("Stall"+str((place_seed+k)%3),Vector3(side*3.42,0,z),angle)
				var keeper=person(Vector3(side*4.45,.32,z-.12),k%4,0)
				keeper[0].rotation.y=angle
				merchants.append(keeper)
			else:
				place("Fence",Vector3(side*3.99,0.,z),angle)
				if k%2==0: place("Cart",Vector3(side*5.1,0,z-1),angle)
			if (k+int(side>0))%2==0:
				var tree=place("Tree",Vector3(side*4.4,0,z-3.36),random.randf_range(-PI,PI))
				tree.scale=Vector3.ONE*random.randf_range(.87,1.27)
			shade_at(Vector3(side*x,.02,z),Vector2(6.8,9.))
			place("House"+str(k%2),Vector3(side*18.,0,z+2.),angle)
	for i in range(4+rank):
		var d=1 if i%2 else -1
		person(Vector3(d*(.91+i*.13),0.,6.-i*5.35),posmod(i+place_seed,5),d)

func shade_at(p:Vector3,size:Vector2,parent:Node=self):
	var blob:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=size
	plane.material=shade
	blob.mesh=plane
	blob.layers=2
	blob.position=p
	parent.add_child(blob)

func person(p:Vector3,style:int,dir:int):
	var root:=Node3D.new()
	root.position=p
	root.rotation.y=PI if dir<0 else 0.
	add_child(root)
	shade_at(Vector3(0,.013,0),Vector2(1.42,1.17),root)
	var actor=Person.new()
	root.add_child(actor)
	actor.build(style,roundi(p.z*3.+p.x),not daylight)
	var gait={"pace":.9+.26*abs(sin(p.z*.91+style)), "travel":0., "wait":0., "browsing":0., "next":0., "speed":1.}
	var pawn=[root,actor,gait,dir,p.z,p.x]
	if dir!=0: walkers.append(pawn)
	return pawn

func _input(event):
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		touring=false
		cam.rotation.y-=event.relative.x*.0033
		cam.rotation.x=clampf(cam.rotation.x-event.relative.y*.0033,-1.3,1.3)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if return_requested.get_connections().is_empty(): get_tree().quit()
			else: return_requested.emit()
			return
		if get_tree().current_scene == self and event.keycode in [KEY_LEFT, KEY_RIGHT]:
			var step = 1 if event.keycode == KEY_RIGHT else -1
			for i in Places.CITIES.size():
				if Places.CITIES[i][0] == town:
					next_stop = Places.CITIES[posmod(i + step, Places.CITIES.size())][0]
					get_viewport().set_input_as_handled()
					get_tree().reload_current_scene()
					break
			return
		if event.keycode==KEY_P:
			touring=not touring
			tour_time=0.
			return
		touring=false
		if event.keycode>=KEY_1 and event.keycode<=KEY_4: view(event.keycode-KEY_1)

func _process(dt):
	time+=dt if shot.is_empty() else .016
	frame+=1
	var v=Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	if touring:
		tour_time=fmod(tour_time+dt,18.)
		if tour_time<8.:
			view(0)
			cam.position+=Vector3(.20*sin(tour_time*.6),.027*sin(tour_time*2.),-tour_time*.67)
			cam.rotation.y+=.06*sin(tour_time*.65)
		elif tour_time<12.:
			view(3)
			cam.position.z-=(tour_time-8.)*.79
			cam.rotation.y-=(tour_time-8.)*.095
		else:
			view(2)
			cam.position.z-=(tour_time-12.)*1.18
			cam.rotation.x+=(tour_time-12.)*.03
	if v!=Vector3.ZERO: touring=false
	cam.position+=v.normalized().rotated(Vector3.UP,cam.rotation.y)*dt*(4. if Input.is_key_pressed(KEY_SHIFT) else 2.)
	cam.position.x=clampf(cam.position.x,-2.16,2.16)
	cam.position.z=clampf(cam.position.z,-28.,15.8)
	var size=get_viewport().get_visible_rect().size
	var width=clampi(roundi(420.*size.x/maxf(1.,size.y)),64,2048)
	if mirror.size.x!=width: mirror.size=Vector2i(width,420)
	reflected.position=cam.position*Vector3(1,-1,1)
	reflected.rotation=cam.rotation*Vector3(-1,1,1)
	reflected.fov=cam.fov
	for l in leaves:
		var phase=time*l[4]+l[3]
		l[0].position=Vector3(l[1]+sin(phase*.89)*.65,8.-fmod(phase,8.),l[2]+.64*cos(phase))
		l[0].rotation=Vector3(phase*3.4,phase,phase*2.)
	for keeper in merchants:
		keeper[1].pose(time,0.,0.,0.,.72+.27*cos(time*.84+keeper[4]))
	for index in walkers.size():
		advance_walker(index,dt if shot.is_empty() else .016)
	if bench:
		if frame==90: start_usec=Time.get_ticks_usec()
		if frame==630:
			print("Luoyang 540 frames: ",540000000./(Time.get_ticks_usec()-start_usec)," fps ",get_viewport().size)
			get_tree().quit()
	if not shot.is_empty() and frame==70:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		print("Frame ",Engine.get_frames_per_second()," ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		get_tree().quit()

func advance_walker(index:int,dt:float):
	var row=walkers[index]
	var body:Node3D=row[0]
	var gait:Dictionary=row[2]
	var dir:int=row[3]
	var lane:float=row[5]
	# Pause beside an actual counter. The travelling lane stays clear of the queue.
	if index%3==1 and time>gait.next:
		for stall in merchants:
			var dz=(stall[4]-body.position.z)*dir
			if stall[5]*dir>0 and dz>.0 and dz<.62:
				gait.wait=3.9+.73*sin(index*2.5)
				gait.next=time+14.
				break
	gait.wait=maxf(0.,gait.wait-dt)
	var stopping=gait.wait>.66
	gait.browsing=move_toward(gait.browsing,1. if stopping else 0.,dt*1.24)
	gait.speed=move_toward(gait.speed,0. if stopping else 1.,dt*1.67)
	var old=body.position
	body.position.z=wrapf(old.z+dir*dt*gait.pace*gait.speed,-41,29)
	lane=lerpf(lane,dir*2.17,gait.browsing)
	var delta=lane-cam.position.x
	var avoid=0. if portrait_mode else 1.-smoothstep(.55,2.,abs(cam.position.z-body.position.z))
	var offset=maxf(0.,.81-abs(delta))*avoid
	var goal=lane+signf(delta+.00001)*offset
	if abs(goal)>2.21:goal=lerpf(lane,cam.position.x-signf(lane)*.8,avoid)
	body.position.x=move_toward(old.x,goal,dt*1.34)
	var change=body.position-old
	if change.length()<1.5: gait.travel+=change.length()
	var base_angle=0. if dir>0 else PI
	var turn=atan2(dir*change.x,maxf(.0001,dir*change.z))
	var desired=base_angle+lerpf(turn,PI*.5,gait.browsing)
	body.rotation.y=lerp_angle(body.rotation.y,desired,1.-exp(-7.*dt))
	var stride=gait.travel*PI/(.526*row[1].scale.z)+row[4]
	var effort=clampf(change.length()/maxf(.001,dt*gait.pace),0.,1.)
	row[1].pose(time,stride,effort,0.,gait.browsing*.68)
