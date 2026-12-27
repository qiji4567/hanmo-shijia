extends RefCounted

const GOODS=preload("res://atlas/shop_goods.gdshader")
static var hamper:ArrayMesh
var _building:WeakRef

func prepare(building)->void:
	_building=weakref(building)
	for entry in [
		["celadon","#77938a",1],["stoneware","#96654e",1],["umber_jar","#554335",1],["iron","#463e34",1],
		["willow_weave","#b89556",2],["split_bamboo","#b38a50",2],["bread_crust","#dab276",4],["hot_coal","#673b22",5],
		["sail_red","#954d3c",3],["sail_blue","#536973",3],["sail_flax","#c9b38a",3],
		["coarse_sack","#9c7952",6],["millet","#c29f64",0],["jujube","#894a37",0],["vegetable","#6c834c",0],
		["fired_clay","#897461",7],["oven_brick","#946f55",7],["fire_dark","#514238",7],["oven_soot","#352e28",7],
		["kiln_coating","#977e66",8]
	]:
		var mat:=ShaderMaterial.new()
		mat.shader=GOODS
		mat.set_meta("shop_detail",true)
		mat.set_shader_parameter("pigment",Color(entry[1]))
		mat.set_shader_parameter("finish",entry[2])
		mat.set_shader_parameter("fabric",preload("res://atlas/surfaces/ramie.jpg"))
		mat.set_shader_parameter("baked_earth",preload("res://atlas/surfaces/shop_oven_clay.png"))
		mat.set_shader_parameter("wheat_crust",preload("res://atlas/surfaces/shop_wheat_crust.png"))
		building._materials[entry[0]]=mat
	# Profiles run from the outside foot to the lip and back down the inner wall.
	# Open mouths and rims give pots and bowls a silhouette even at eye level.
	building._shapes["wine_jar"]=_turned([Vector2(.26,0),Vector2(.36,.05),Vector2(.49,.46),Vector2(.48,.63),Vector2(.39,.77),Vector2(.20,.86),Vector2(.17,.93),Vector2(.22,.95),Vector2(.22,1.),Vector2(.16,1.),Vector2(.15,.90),Vector2(.25,.72),Vector2(.02,.26)])
	building._shapes["bowl"]=_turned([Vector2(.18,0),Vector2(.28,.08),Vector2(.39,.40),Vector2(.48,.82),Vector2(.5,.94),Vector2(.48,1.),Vector2(.44,.97),Vector2(.38,.55),Vector2(.23,.15),Vector2(.01,.14)])
	building._shapes["hamper"]=hamper_mesh()
	building._shapes["steamer"]=_turned([Vector2(.43,0.),Vector2(.47,.04),Vector2(.47,.13),Vector2(.45,.17),Vector2(.455,.81),Vector2(.49,.85),Vector2(.49,.96),Vector2(.47,1.),Vector2(.43,.98),Vector2(.405,.19),Vector2(.01,.15)])
	building._shapes["wicker_lid"]=_turned([Vector2(.5,0),Vector2(.50,.15),Vector2(.46,.33),Vector2(.31,.65),Vector2(.10,.90),Vector2(.02,1.)])
	building._shapes["grain_sack"]=_turned([Vector2(.24,0),Vector2(.45,.07),Vector2(.50,.32),Vector2(.45,.76),Vector2(.31,.91),Vector2(.12,.94),Vector2(.17,1.)],true)
	building._shapes["flatbread"]=_turned([Vector2(.21,0),Vector2(.43,.14),Vector2(.50,.40),Vector2(.47,.62),Vector2(.35,.87),Vector2(.20,.96),Vector2(.01,1.)],true)
	building._shapes["sunshade"]=_sunshade()
	var board_dust:=ShaderMaterial.new()
	board_dust.shader=preload("res://atlas/shop_flour.gdshader")
	board_dust.set_meta("shop_detail",true)
	building._materials["board_dust"]=board_dust
	var powder:=PlaneMesh.new()
	powder.size=Vector2.ONE
	building._shapes["flour_dusting"]=powder
	preload("res://atlas/shop_kiln.gd").prepare(building)

static func hamper_mesh()->ArrayMesh:
	if hamper==null:
		hamper=_turned([Vector2(.30,0),Vector2(.40,.10),Vector2(.48,.68),Vector2(.50,.89),Vector2(.50,.97),
			Vector2(.47,1.),Vector2(.435,.93),Vector2(.39,.25),Vector2(.02,.17)])
	return hamper

static func _turned(profile:Array,uneven:=false)->ArrayMesh:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments:=28
	for row in range(profile.size()-1):
		for col in segments:
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var i:int=row+corner.y
				var u:=float(col+corner.x)/segments
				var angle:=TAU*u
				var p:Vector2=profile[i]
				var change:Vector2=profile[mini(i+1,profile.size()-1)]-profile[maxi(0,i-1)]
				var outward:=Vector3(cos(angle),0.,sin(angle))
				var scale_r:=1.+(.043*sin(angle*5.+p.y)+.023*cos(angle*3.-p.y*4.) if uneven else 0.)
				tool.set_uv(Vector2(u,p.y))
				tool.set_normal((outward*change.y-Vector3.UP*change.x).normalized())
				tool.add_vertex(outward*p.x*scale_r+Vector3.UP*p.y)
	tool.index()
	return tool.commit()

func _sunshade()->ArrayMesh:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows:=8
	var cols:=32
	for j in rows:
		for i in cols:
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var u:=float(i+corner.x)/cols
				var v:=float(j+corner.y)/rows
				var run:=minf(v/.75,1.)
				var flap:=maxf((v-.75)/.25,0.)
				var crease:=sin(u*TAU*5.)*.024+.015*sin(u*TAU*11.+run*3.)
				var y:=-.36*run-.18*sin(run*PI)-.13*sin(u*PI)+crease*(.2+.8*v)
				y-=flap*(.19+.055*cos(u*TAU*6.))
				tool.set_uv(Vector2(u,v))
				tool.add_vertex(Vector3(u-.5,y,run+.025*flap+crease*flap))
	tool.generate_normals()
	tool.index()
	return tool.commit()

func dress(parent:Node3D,f:Transform3D,site:Dictionary,h:float,fixtures:Dictionary)->void:
	var a=_building.get_ref()
	var w:float=site.size.x
	var d:float=site.size.y
	var face:=d*.5
	var front:=f.translated_local(Vector3(0,0,face))
	var trades:bool=site.id in ["food","tea","market","workshop"]
	var fabric:String={"food":"sail_red","tea":"sail_blue","market":"sail_red","workshop":"sail_flax","music":"sail_red","guesthouse":"sail_blue"}.get(site.id,"sail_flax")
	# Each bay carries a separate awning. The central opening keeps the board,
	# footpath and long view into the workroom clear.
	for side:float in [-1.,1.]:
		var bay_x:float=side*w*.335
		var width:=w*.255
		for x:float in [side*w*.20,side*(w*.5-.24)]:
			a._box("timber",front,Vector3(x,h-.30,-.28),Vector3(.44,.24,.55))
			a._beam("timber",front,Vector3(x,h-.62,-.27),Vector3(x,h-.11,.45),.14,.16)
			a._box("vermillion" if site.id in ["office","music"] else "timber",front,Vector3(x,h-.12,.10),Vector3(.79,.12,.41))
		if trades or site.id in ["music","guesthouse"]:
			var y:=minf(h-.15,3.14)
			a._part(fabric,"sunshade",front,Vector3(bay_x,y,.0),Vector3(width,1.,1.40))
			a._beam("timber",front,Vector3(bay_x-width*.5,y-.38,1.39),Vector3(bay_x+width*.5,y-.38,1.39),.065,.065)
			for end:float in [-1.,1.]:
				var x:=bay_x+end*width*.5
				a._beam("timber",front,Vector3(x,y-.90,-.20),Vector3(x,y-.38,1.37),.063,.085)
				a._beam("reed",front,Vector3(x,y+.01,-.15),Vector3(x,y-.38,1.39),.016,.016)
	# Purlins, pegs and relief on the sign catch light beneath the high eave.
	var edge:=maxf(2.9,str(site.name).length()*.44+.35)
	for y:float in [h-.76,h-.18]:
		a._box("grain",front,Vector3(0,y,-.046),Vector3(edge-.13,.026,.018))
	for side:float in [-1.,1.]:
		a._box("grain",front,Vector3(side*(edge*.5-.08),h-.47,-.046),Vector3(.023,.56,.018))
		a._part("clay","jar",front,Vector3(side*(edge*.5-.16),h-.47,-.032),Vector3(.062,.062,.048))
	for j in ceili(w/.46):
		var x:float=lerpf(-w*.48,w*.48,float(j)/maxf(1.,ceili(w/.46)-1.))
		a._beam("timber",front,Vector3(x,h+.11,-.65),Vector3(x,h-.05,.65),.082,.09)
	# Side wall foundations and latticed vents. These stay inside the wall width.
	for side:float in [-1.,1.]:
		var wall:Transform3D=f*a._frame(side*(w*.5-.22),0.,-.35,-side*.5*PI)
		a._box("stone",wall,Vector3(0,.20,0),Vector3(d-.95,.40,.18))
		# Leave clearance for both rails and the outward travel of the leaves.
		if site.id=="guesthouse":
			a._box("timber",wall,Vector3(0,2.52,0),Vector3(d-.9,.12,.18))
			for at:float in [-d*.5+.62,d*.5-1.51]:
				a._box("timber",wall,Vector3(side*(at+.35),h*.43,.03),Vector3(.17,h*.86,.18))
			continue
		a._box("timber",wall,Vector3(0,1.80,0),Vector3(d-.9,.12,.18))
		for along:float in [-.25,0.,.25]:
			a._box("timber",wall,Vector3(along*d,h*.43,.03),Vector3(.17,h*.86,.18))
	# Every neighbourhood has its own shop silhouette and merchandise.
	match site.id:
		"food": _bakery(a,parent,f,w,d,fixtures)
		"tea": _tea(a,f,w,d,fixtures)
		"market": _produce(a,f,w,d)
		"workshop": _joiner(a,f,w,d)
		"guesthouse","music":
			for side:float in [-1.,1.]:
				_lamp(a,front,Vector3(side*(w*.5-.72),2.28,.35))
			_crate(a,f,Vector3(-w*.43,0.,-d*.24),Vector3(.85,.56,.70))
			_vessel(a,f,Vector3(-w*.43,.56,-d*.24),.45,.58,"celadon")
		"office","school","guard":
			for j in 3:
				var x:float=-w*.40+j*.64
				_crate(a,f,Vector3(x,0.,-.39*d),Vector3(.61,.43,.52))
				for k in 4:
					var roll:=f.translated_local(Vector3(x-.16+k*.09,.52,-.39*d))
					a._part("reed","pole",roll.rotated_local(Vector3.RIGHT,PI*.5),Vector3.ZERO,Vector3(.072,.52,.072))

func _vessel(a,f:Transform3D,base:Vector3,width:float,height:float,glaze:String)->void:
	a._part(glaze,"wine_jar",f,base,Vector3(width,height,width))

func _basket(a,f:Transform3D,base:Vector3,w:float,h:float)->void:
	a._part("willow_weave","hamper",f,base,Vector3(w,h,w*.93))
	for y:float in [.20,.75,.94]:
		a._part("split_bamboo","steamer",f,base+Vector3.UP*h*y,Vector3(w*(.80+.14*y),.021,w*(.74+.14*y)))
	for side:float in [-1.,1.]:
		for j in 6:
			var t:=PI*(float(j)/6.)
			var t2:=PI*(float(j+1)/6.)
			var p:=Vector3(side*w*(.44+.037*sin(t)),h*(.86+.41*sin(t)),w*.155*cos(t))
			var q:=Vector3(side*w*(.44+.037*sin(t2)),h*(.86+.41*sin(t2)),w*.155*cos(t2))
			a._beam("willow_weave",f,base+p,base+q,.022,.022)

func street_wares(a,f:Transform3D,p:Vector3,sort:int)->void:
	if sort==0:
		_vessel(a,f,p,.53,.60,"stoneware")
		return
	_basket(a,f,p,.65,.24)
	for j in 9:
		var theta:=j*2.4
		var r:=.18*sqrt(j/8.)
		a._part("jujube" if sort==1 else "vegetable","jar",f,p+Vector3(r*cos(theta),.235+.023*(j%3),r*sin(theta)),Vector3(.15,.127,.14))

func _crate(a,f:Transform3D,p:Vector3,size:Vector3)->void:
	for side:float in [-1.,1.]:
		for j in 3:
			var y:float=(j+.5)*size.y/3.
			a._box("timber",f,p+Vector3(0,y,side*size.z*.5),Vector3(size.x,size.y*.29,.046))
			a._box("timber",f,p+Vector3(side*size.x*.5,y,0),Vector3(.045,size.y*.29,size.z))
		a._beam("reed",f,p+Vector3(-.46*size.x,.06,side*(.5*size.z+.024)),p+Vector3(.46*size.x,size.y-.06,side*(.5*size.z+.024)),.056,.044)
		a._box("timber",f,p+Vector3(0,size.y,side*size.z*.5),Vector3(size.x+.03,.076,.076))
	for j in 5:
		a._box("timber",f,p+Vector3((j-2)*size.x*.19,size.y-.035,0.),Vector3(size.x*.18,.056,size.z))

func _lamp(a,f:Transform3D,p:Vector3)->void:
	a._beam("timber",f,p+Vector3(-.14,.38,-.45),p+Vector3(0,.38,.06),.065,.073)
	a._beam("reed",f,p+Vector3(0,.37,0),p+Vector3(0,.14,0),.014,.015)
	a._part("stoneware","bowl",f,p,Vector3(.31,.13,.31))
	a._part("hot_coal","jar",f,p+Vector3(0,.15,0),Vector3(.036,.079,.032))

func _bakery(a,parent:Node3D,f:Transform3D,w:float,d:float,fix:Dictionary)->void:
	var front:=d*.5
	var board_y:float=preload("res://atlas/city_workstations.gd").KNEADING_BOARD_Y
	var bench:=f.translated_local(Vector3(fix.knead.x,0.,fix.knead.y))
	a._part("board_dust","flour_dusting",bench,Vector3(-.22,board_y+.0015,0.),Vector3(1.52,1.,.63))
	a._part("stoneware","bowl",bench,Vector3(1.02,.918,-.10),Vector3(.33,.16,.34))
	a._part("board_dust","flour_dusting",bench,Vector3(1.02,1.046,-.10),Vector3(.25,1.,.24))
	var sale:=f.translated_local(Vector3(fix.counter.x,.923,fix.counter.y))
	# Three shallow trays carry blistered flat cakes at different stages of sale.
	for tray in 3:
		var cx:float=(tray-1)*.89
		a._part("split_bamboo","steamer",sale,Vector3(cx,0.,0.),Vector3(.84,.078,.70))
		for j in 7:
			var theta:float=j*2.4+tray
			var radius:float=.19*sqrt(j/6.)
			var at:=Vector3(cx+cos(theta)*radius,.045+floori(j/4.)*.064,sin(theta)*radius*.78)
			a._part("bread_crust","flatbread",sale,at,Vector3(.29,.094,.23))
	# Bamboo steamers rise from the display end beside the customer queue.
	var stack:=Vector3(w*.405,0.,front+.21)
	_crate(a,f,stack,Vector3(1.20,.59,.93))
	for tier in 4:
		a._part("split_bamboo","steamer",f,stack+Vector3(0,.59+tier*.16,0.),Vector3(.81,.17,.81))
		for side:float in [-1.,1.]:
			a._beam("stoneware",f,stack+Vector3(side*.27,.61+tier*.16,.270),stack+Vector3(side*.29,.72+tier*.16,.282),.025,.031)
	a._part("willow_weave","wicker_lid",f,stack+Vector3(0,1.23,0.),Vector3(.85,.18,.85))
	a._beam("timber",f,stack+Vector3(-.10,1.39,0.),stack+Vector3(-.077,1.46,0.),.038,.035)
	a._beam("timber",f,stack+Vector3(.10,1.39,0.),stack+Vector3(.077,1.46,0.),.038,.035)
	a._beam("timber",f,stack+Vector3(-.077,1.46,0.),stack+Vector3(.077,1.46,0.),.038,.035)
	for j in 3:
		var x:float=-w*.445+(j%2)*.56
		var z:float=front+.30-floori(j/2.)*.55
		a._part("coarse_sack","grain_sack",f,Vector3(x,0.,z),Vector3(.66,.61+.10*j,.55))
		a._part("reed","steamer",f,Vector3(x,.55+.096*j,z),Vector3(.19,.026,.17))
	var oven:=f.translated_local(Vector3(fix.oven.x,0,fix.oven.y))
	preload("res://atlas/shop_kiln.gd").lay(a,oven)
	# Split wood, flour storage and the baker's peels occupy the wall-side bays.
	var rack:=f.translated_local(Vector3(-w*.37,0.,-d*.36))
	for i in 3:
		for j in range(4-i):
			var at:=Vector3((j+i*.5-1.5)*.19,.11+i*.14,.0)
			a._part("timber","pole",rack.translated_local(at).rotated_local(Vector3.RIGHT,PI*.5+.02*(j%2)),Vector3.ZERO,Vector3(.18,.94,.16))
	for index in 3:
		var x:float=-w*.45+index*.24
		var z:float=-d*.29
		a._beam("timber",f,Vector3(x,.04,z),Vector3(x+.23,1.91,z-.20),.047,.054)
		a._part("timber","jar",f,Vector3(x+.24,1.88,z-.22),Vector3(.22,.37,.05))
	for j in 3:
		_vessel(a,f,Vector3(-w*.433,0.,-d*.06+j*.61),.47+j*.035,.67-j*.064,"stoneware" if j%2 else "umber_jar")
	var chimney:=oven.translated_local(Vector3(-.32,0,-.56))
	var hearth:=preload("res://atlas/shop_hearth.gd").new()
	parent.add_child(hearth)
	hearth.build(oven,chimney*Vector3(0,5.82,0),f*(stack+Vector3.UP*1.4))

func _tea(a,f:Transform3D,w:float,d:float,fix:Dictionary)->void:
	for key in ["left_table","right_table"]:
		var t:=f.translated_local(Vector3(fix[key].x,.927,fix[key].y))
		a._box("timber",t,Vector3(0,.012,0),Vector3(1.92,.040,.57))
		for j in 4: a._part("celadon","bowl",t,Vector3(-.68+j*.43,.037,.10),Vector3(.24,.11,.24))
		_vessel(a,t,Vector3(.22,.04,-.11),.26,.35,"umber_jar")
	var crate:=Vector3(w*.405,0.,d*.50+.27)
	_crate(a,f,crate,Vector3(1.21,.46,.85))
	_vessel(a,f,crate+Vector3(-.28,.47,0.),.43,.57,"celadon")
	_vessel(a,f,crate+Vector3(.24,.47,.10),.42,.42,"stoneware")
	for j in 3: _basket(a,f,Vector3(-w*.43,0.,-d*.24+j*.70),.69,.49+.11*j)
	_lamp(a,f,Vector3(-w*.39,2.09,d*.49))

func _produce(a,f:Transform3D,w:float,d:float)->void:
	for side:float in [-1.,1.]:
		var stall:=f.translated_local(Vector3(side*w*.28,.93,.60))
		for bin in 3:
			var at:=Vector3((bin-1)*.89,0,0)
			_basket(a,stall,at,.75,.25)
			for j in 11:
				var angle:=j*2.4
				var r:=.21*sqrt(j/10.)
				a._part(["jujube","vegetable","millet"][bin],"jar",stall,at+Vector3(r*cos(angle),.225+.035*(j%3),r*sin(angle)),Vector3(.17,.13,.15))
		_crate(a,f,Vector3(side*w*.40,0,d*.49+.21),Vector3(1.19,.62,.83))
		_basket(a,f,Vector3(side*w*.40,.63,d*.49+.21),.67,.39)

func _joiner(a,f:Transform3D,w:float,d:float)->void:
	for j in 4:
		var x:float=-w*.40+j*.26
		a._beam("timber",f,Vector3(x,.06,-.37*d+.46),Vector3(x+.31,2.32+.18*(j%2),-.37*d),.13,.16)
	var wood:=f.translated_local(Vector3(w*.40,0.,d*.50+.14))
	_crate(a,wood,Vector3.ZERO,Vector3(1.20,.54,.86))
	for j in 4:
		a._box("timber",wood,Vector3(0,.60+j*.085,0.),Vector3(1.34,.08,.28))
