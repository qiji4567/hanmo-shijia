extends RefCounted
## A continuous roof sheet with independent front flaps. UV2 holds the
## flap mask and the amount of motion allowed by the support crossbars.
const SHADER=preload("res://atlas/market_awning.gdshader")
const LINEN=preload("res://luoyang/rough_linen_Diffuse.jpg")
const PALETTES=[
	["#874433","#425d6c","#b58559","#e2b465"],
	["#a56e3d","#874126","#736044","#efd498"],
	["#3a5362","#586f55","#763c3b","#dac693"],
	["#375b62","#526d7c","#96734d","#e1c89d"]]
static var shapes:Dictionary={}
var cloth:Dictionary={}
var style:=0
var count:=0

func setup(place:String):
	if place in ["武威","敦煌","武都","晋阳","辽东","蓟"]:style=1
	elif place in ["成都","竹里村","梓潼","汉中","锦水乡"]:style=2
	elif place in ["会稽","长沙","南海","建业","江浦镇","交趾"]:style=3

func depth()->float:
	return [1.26,1.18,1.35,1.46][style]

func vertex(st:SurfaceTool,u:float,v:float,flap:bool,k:int):
	var x=(u-.5)*4.15
	# The side rafters take the load under rain, not only the front rail.
	var valley=sin(PI*v)*smoothstep(.05,.56,absf(absf(x)-1.75))
	var y=lerpf(2.61,2.32,v)
	var z=lerpf(-1.12,depth(),v)
	var folds=sin(u*TAU*14.+.77*sin(u*23.))
	y+=valley*(.019*folds-.112-.021*sin(PI*u))
	var free=valley
	if flap:
		var scallop=sin(PI*(u*7.-k))
		var length:float=[.232,.174,.258,.212][style]
		y=2.32-v*(length+.041*scallop+.022*sin(k*4.31))
		z=depth()+v*(.028*folds+.021*sin(u*43.))
		x+=v*(.5-(u*7.-k))*.015
		free=v*v
	st.set_uv(Vector2(u,v))
	st.set_uv2(Vector2(1. if flap else 0.,maxf(0.,free)))
	st.add_vertex(Vector3(x,y,z))

func surface(st:SurfaceTool,flap:bool,k:=0):
	var cols=10 if flap else 70
	var rows=5 if flap else 12
	for j in rows:
		for i in cols:
			for n in [0,1,2,2,1,3]:
				var u=(i+(n%2))/float(cols)
				var v=(j+int(n/2.))/float(rows)
				if flap:u=(u+k)/7.
				vertex(st,u,v,flap,k)

func shape()->ArrayMesh:
	if not shapes.has(style):
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(0)
		surface(st,false)
		for k in 7:surface(st,true,k)
		st.generate_normals()
		st.index()
		shapes[style]=st.commit()
	return shapes[style]

func put(parent:Node3D,frame:Transform3D,key:int):
	var variant=posmod(key,3)
	if not cloth.has(variant):
		var mat=ShaderMaterial.new()
		mat.shader=SHADER
		mat.set_shader_parameter("linen",LINEN)
		for pair in [["dye",variant],["border",3]]:
			var color=Color(PALETTES[style][pair[1]])
			mat.set_shader_parameter(pair[0],Vector3(color.r,color.g,color.b))
		mat.set_shader_parameter("style",float(style))
		cloth[variant]=mat
	var panel=MeshInstance3D.new()
	panel.name="MarketCanopy"+str(count)
	panel.mesh=shape()
	panel.material_override=cloth[variant]
	panel.transform=frame
	panel.extra_cull_margin=.24
	panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	panel.visibility_range_end=154.
	parent.add_child(panel)
	count+=1

func weather(w:Dictionary):
	var wind:Vector2=w.get("wind",Vector2.ZERO)
	for mat in cloth.values():
		mat.set_shader_parameter("wind",wind.limit_length(14.))
		mat.set_shader_parameter("wet",clampf(w.wetness,0.,1.))
		mat.set_shader_parameter("snow",clampf(w.snow,0.,1.))
