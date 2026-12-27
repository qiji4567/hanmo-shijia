extends MeshInstance3D
## A demonstration piece at the rear edge of the counter. This is a
## visual prop only. No purchase or change to the player's stock occurs.
const Produce=preload("res://atlas/market_produce.gd")
const Builder=preload("res://atlas/local_mesh_builder.gd")
var rest:=Vector3.ZERO
var held:=false
var lifts:=0
var highest:=0.
var contact:=0.
var kind:=0

func setup(index:int,counter:Vector3):
	kind=index
	name="TradeSample"
	var b=Builder.new()
	var up=Vector3.UP
	var height=.058
	match kind:
		0:
			Produce.fruit(b,Vector3.ZERO,0,1.63,.063,true)
		1:
			height=.069
			var profile=[[-.068,.035],[-.059,.04],[-.02,.064],[.024,.071],[.047,.051],[.054,.049],[.062,.056],[.069,.056],[.068,.044],[.041,.044],[.011,.051],[-.038,.035],[-.039,0.]]
			for i in profile.size()-1:
				b.tube(up*profile[i][0],up*profile[i+1][0],profile[i][1],profile[i+1][1],Color("c99757") if i in [1,5,6] else Color("478379"),24)
		_:
			var x=Vector3.RIGHT
			b.tube(-x*.128,x*.128,.019,.019,Color("906039"),16)
			b.tube(-x*.106,x*.106,.052,.052,Color("96402e"),24)
			for s in [-1,1]:b.tube(x*.063*s,x*.077*s,.054,.054,Color("dcb371"),20)
	mesh=b.finish()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.34 if kind==1 else .68
	material_override=Produce.skin() if kind==0 else mat
	rest=counter+up*height
	position=rest

func present(body:Node3D,working:bool):
	visible=working
	if not working:
		held=false
		position=rest
		return
	var grip:Vector3=body.palm(1)+Vector3.UP*.039
	var home=get_parent_node_3d().to_global(rest) if get_parent_node_3d()!=null else rest
	var distance=grip.distance_to(home)
	var beat:float=body.trade_beat
	if not held and beat>=1.24 and beat<1.95 and distance<.086:
		held=true
		lifts+=1
		contact=distance
	if beat>4.33 or beat<1.18:held=false
	var weight=smoothstep(1.32,1.87,beat)*(1.-smoothstep(3.84,4.33,beat)) if held else 0.
	global_position=home.lerp(grip,weight)
	rotation.z=sin(beat*3.4)*.17*weight
	highest=maxf(highest,global_position.y-home.y)
