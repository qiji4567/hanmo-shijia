extends RefCounted
## Shared detail meshes are placed on the simulation's existing parcels.
const Produce=preload("res://atlas/market_produce.gd")
const ARCH=preload("res://luoyang/market.glb")
const FABRICS={"wood":"rough_wood","brick":"castle_brick_01","cloth":"rough_linen","plaster":"clay_plaster","tile":"grey_roof_tiles","thatch":"thatch_roof_angled","pot":"clay_plaster"}
static var meshes:Dictionary={}
var materials:Dictionary={}
var root:Node3D
var locality:int
var rank:int
var wicks:Array[Vector3]=[]
var lights:Array[OmniLight3D]=[]
var anchor:=Vector3.INF
var region=Vector3.ONE
var district_name=""
var awnings=preload("res://atlas/market_awning.gd").new()
const FINISH=preload("res://atlas/market_material.gdshader")
const KINDS={"light":1,"paper":2,"pot":3,"cloth":4,"leaf":5,"tile":6}


func setup(parent:Node3D,town:String,tier:int):
	locality=posmod(town.hash(),9991)
	rank=tier
	district_name=town
	awnings.setup(town)
	if town in ["武威","武都","敦煌","晋阳","辽东","蓟"]:region=Vector3(1.14,1.032,.87)
	elif town in ["成都","竹里村","梓潼","汉中","锦水乡"]:region=Vector3(.96,1.055,.947)
	elif town in ["会稽","长沙","南海","建业","江浦镇","交趾"]:region=Vector3(.944,1.04,1.073)
	root=Node3D.new()
	root.name="StreetDetails"
	parent.add_child(root)
	if meshes.is_empty():
		var library=ARCH.instantiate()
		for module in library.get_children(): meshes[module.name]=module.mesh
		library.free()

func put(key:String,frame:Transform3D,size:=Vector3.ONE,reach:=75.) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	node.mesh=meshes[key]
	node.transform=frame.scaled_local(size)
	node.visibility_range_end=reach
	node.visibility_range_end_margin=4.
	for i in node.mesh.get_surface_count():
		var k=node.mesh.surface_get_material(i).resource_name
		if not materials.has(k):
			var m=ShaderMaterial.new()
			m.shader=FINISH
			m.set_shader_parameter("kind",KINDS.get(k,0))
			m.set_shader_parameter("region",region)
			if FABRICS.has(k):
				m.set_shader_parameter("surface_tex",load("res://luoyang/"+FABRICS[k]+"_Diffuse.jpg"))
				m.set_shader_parameter("grain",.82)
			if k=="leaf":m.set_shader_parameter("surface_tex",preload("res://atlas/oak_bough.png"))
			materials[k]=m
		node.set_surface_override_material(i,materials[k])
	root.add_child(node)
	if key=="Lantern": wicks.append(frame.origin+Vector3.DOWN*.21)
	return node

func porch(frame:Transform3D,w:float,height:float,front:float,formal:bool):
	var key=posmod(locality+int(frame.origin.x*3.+frame.origin.z),13)
	for side in [-1.,1.]:
		if formal or w>6.1:
			put("Brackets",frame.translated_local(Vector3(side*w*.5,height-.54,front)),Vector3(.64,.74,.59),51.)
		if formal or (side<0 and key<7 and w>4.8):
			put("Lantern",frame.translated_local(Vector3(side*w*.315,height-.64,front+.19)),Vector3.ONE*(1.14 if formal else .77),56.)

func stand(frame:Transform3D,index:int):
	var stock=posmod(index+locality,3)
	var counter=put("Stall"+str(stock),frame.translated_local(Vector3(0,0,.38)),Vector3(.94,1.,1.),100.)
	if stock==0:Produce.dress(counter,awnings.style)
	put("Lantern",frame.translated_local(Vector3(-1.53,1.85,1.05)),Vector3.ONE*.72,65.)
	var sign=Label3D.new()
	sign.text=["果","陶","布"][stock]
	sign.transform=frame.translated_local(Vector3(2.59,2.71,.658))
	var font=SystemFont.new()
	font.font_names=["Xingkai SC","STXingkai","Kaiti SC","Songti SC"]
	sign.font=font
	sign.outline_size=2
	sign.font_size=88
	sign.pixel_size=.0047
	sign.modulate=Color("#291914" if (index-int(frame.origin.x>0.))%3==0 else "#fff0c7")
	sign.visibility_range_end=34.
	root.add_child(sign)


func market_lane(architecture):
	# The south wall of the new row sits behind the north counters. The
	# existing east-west road, well and home door transforms stay free.
	for side in [-1.,1.]:
		var origin=Vector3(side*10.39,0.,-3.26)
		if rank>=3:
			var shop_frame=Transform3D(Basis.IDENTITY,origin)
			var key="Shop"+str(posmod(locality+int(side),3))
			put(key,shop_frame,Vector3.ONE,175.)
			architecture._collision(shop_frame,Vector3(0,1.51,-2.84),Vector3(7.94,3.1,5.78))
			for k in [-1.,1.]:
				architecture._collision(shop_frame,Vector3(k*3.8,1.4,.72),Vector3(.3,2.8,.3))
			var other=Transform3D(Basis(Vector3.UP,PI),Vector3(side*10.79,0,24.4))
			put("Shop2" if rank<5 else "Shop1",other,Vector3.ONE,168.)
			architecture._collision(other,Vector3(0,1.51,-2.84),Vector3(7.94,3.1,5.78))
		else:
			var lot=Transform3D(Basis.IDENTITY,Vector3(side*9.12,0.,-3.25))
			put("House"+str(mini(1,rank)),lot,Vector3(.72,.97,.92),155.)
			architecture._collision(lot,Vector3(0,1.18,-1.96),Vector3(4.72,2.4,4.21))
		for z in [-10.05,14.2,31.33]:
			if z==14.2 and side<0: continue
			var tree=Transform3D(Basis(Vector3.UP,z+locality),Vector3(side*6.28,0,z))
			put("Tree",tree,Vector3.ONE*(.96+.14*sin(z+locality)),150.)
			architecture._collision(tree,Vector3(.08,1.31,0),Vector3(.47,2.65,.47))
		if rank<3:
			put("Fence",Transform3D(Basis(Vector3.UP,PI*.5),Vector3(side*7.5,0,23.6)),Vector3.ONE,58.)

func trade_sign(frame:Transform3D,word:String,style:int,size:float):
	put("Flag"+str(style),frame,Vector3.ONE*size,84.)
	var mark=Label3D.new()
	mark.text=word
	var font=SystemFont.new()
	font.font_names=["STKaiti","Kaiti SC","Songti SC","PingFang SC"]
	mark.font=font
	mark.font_size=112
	mark.pixel_size=.0052*size
	mark.outline_size=2
	mark.modulate=Color("ffe3a0") if style!=2 else Color("452722")
	mark.transform=frame.translated_local(Vector3(.48,3.46,.036)*size)
	mark.visibility_range_end=62.
	root.add_child(mark)

func streets(city):
	# Keep the clear road and household thresholds. All newly solid volumes
	# occupy the empty verge between the central avenue and the garden walls.
	var wares=["酒","帛","陶","漆","藥","糧","茶","履"]
	if region.x>1.1:wares=["馬","皮","酒","鹽","弓","粟","革","布"]
	elif region.z>1.:wares=["漁","米","茶","漆","舟","絲","陶","果"]
	for side in [-1.,1.]:
		for j in 2:
			var p=Vector3(side*(7.24+7.54*j),0.,-1.23)
			var yaw=.62 if side<0 else -.56
			if rank<2 and j>0:continue
			var f=Transform3D(Basis(Vector3.UP,yaw),p)
			var code=posmod(locality+j+int(side),8)
			trade_sign(f,wares[code],code%3,.76 if rank<3 else 1.02)
			city._collision(f,Vector3(0,1.35,0),Vector3(.14,2.7,.14))
		for j in 4:
			var z=[-26.8,-13.73,15.68,35.27][j]
			if rank<3 and j!=3:continue
			var f=Transform3D(Basis(Vector3.UP,-side*PI*.5),Vector3(side*7.44,0,z))
			var style=posmod(locality+int(side)*2+j,3)
			var rural=rank<3
			if rural:
				put("House"+str(style),f,Vector3(.8,.91,.88),118.)
				city._collision(f,Vector3(0,1.15,-1.94),Vector3(4.93,2.34,4.02))
			else:
				var key="Shop"+str(style if rank>3 else 2)
				put(key,f,Vector3(.88,.96,.84),148.)
				city._collision(f,Vector3(0,1.45,-2.41),Vector3(6.96,3.,4.81))
				for col in [-3.34,3.34]:
					city._collision(f,Vector3(col,1.41,.6),Vector3(.24,2.82,.26))
				var sign=f.translated_local(Vector3(-2.85,0,1.41))
				trade_sign(sign,wares[posmod(j+locality+int(side),8)],style,.87)
				put("Lantern",f.translated_local(Vector3(2.42,2.71,1.44)),Vector3.ONE,64.)
				wicks.append(f*Vector3(-2.35,2.41,1.49))
		for j in 3:
			var z=[-17.84,10.08,29.83][j]
			var f=Transform3D(Basis(Vector3.UP,z+locality*.02),Vector3(side*5.83,0,z))
			if j!=2 and (rank>2 or side<0):continue
			put("Tree",f,Vector3.ONE*(1.03+.21*sin(locality+j)),140.)
			city._collision(f,Vector3(0,1.23,0),Vector3(.42,2.52,.42))
		if rank>=3:
			for z in [2.94,7.59]:
				var f=Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3(side*13.,.046,z))
				put("Litter",f,Vector3( .31,.65,1.),37.)
		else:
			put("Fence",Transform3D(Basis(Vector3.UP,PI*.5),Vector3(side*7.1,0,-12.)),Vector3.ONE,75.)
	for i in 6:
		var light=OmniLight3D.new()
		light.light_color=Color("ffad61")
		light.omni_range=5.45
		light.omni_attenuation=1.1
		light.shadow_enabled=false
		light.hide()
		lights.append(light)
		root.add_child(light)

func illuminate(camera:Vector3,daylight:float,hour:float,weather:Dictionary,season:int):
	awnings.weather(weather)
	var dusk=1.-smoothstep(16.2,19.,hour)
	var night=maxf(1.-daylight,1.-dusk)
	for mat in materials.values():
		mat.set_shader_parameter("night",night)
		mat.set_shader_parameter("wet",weather.wetness)
		mat.set_shader_parameter("snow",weather.snow)
		mat.set_shader_parameter("weathering",1. if season==2 else .08)
	if camera.distance_squared_to(anchor)>6.25:
		anchor=camera
		wicks.sort_custom(func(a:Vector3,b:Vector3):return a.distance_squared_to(anchor)<b.distance_squared_to(anchor))
	for j in lights.size():
		var glow=lights[j]
		glow.visible=j<wicks.size() and camera.distance_squared_to(wicks[j])<22.*22.
		if glow.visible:
			glow.position=wicks[j]
			glow.light_energy=(.31+2.17*night)*(1.-smoothstep(12.,22.,camera.distance_to(wicks[j])))
