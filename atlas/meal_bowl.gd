extends RefCounted
## A hollow, footed bowl for near views. Uses the existing actor's prop and
## inventory. Restore the lightweight mesh and attachment when leaving range.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const SIDES=40
static var models:Dictionary={}
static var glaze:StandardMaterial3D

static func point(j:int,v:Vector2)->Vector3:
	var angle=TAU*j/SIDES
	return Vector3(sin(angle)*v.x,v.y,cos(angle)*v.x)

static func prepare(drink:bool,empty:=false):
	var key:Variant="empty" if empty else drink
	if models.has(key):return
	var b=Builder.new()
	var profile=[Vector2(0,-.039),Vector2(.036,-.039),Vector2(.037,-.032),Vector2(.049,-.029),
		Vector2(.068,-.016),Vector2(.082,.001),Vector2(.087,.012),Vector2(.091,.027),
		Vector2(.093,.033),Vector2(.088,.035),Vector2(.084,.026),Vector2(.076,.004),
		Vector2(.06,-.012),Vector2(.037,-.024),Vector2(0,-.024)]
	for j in SIDES:
		for k in profile.size()-1:
			var shade=Color("#823a22").lerp(Color("#bf6237"),.38+.11*sin(j*13.2))
			if k in [1,5,7,8]:shade=Color("#3a241c")
			if k==6 and j%4<2:shade=Color("#da9251")
			var a=point(j,profile[k])
			var c=point(j+1,profile[k])
			var d=point(j,profile[k+1])
			var e=point(j+1,profile[k+1])
			if k>0:b.tri(a,d,c,shade)
			if k<profile.size()-2:b.tri(d,e,c,shade)
		if empty:continue
		var edge=Vector2(.080,.016)
		b.tri(Vector3.UP*.016,point(j+1,edge),point(j,edge),Color("#68858b" if drink else "#d39b51"))
	if not drink and not empty:
		for i in 115:
			var r=sqrt((i+.5)/115.)
			var theta=2.39996*i
			var grain=Vector3(cos(theta)*.075*r,.016+.008*(1.-r*r),sin(theta)*.075*r)
			b.ellipsoid(grain,Vector3(.006,.004,.006),Color("#f7d794").lerp(Color("#c08030"),.45+.44*sin(72.3*i)),4)
	models[key]=b.finish()
	if glaze==null:
		glaze=StandardMaterial3D.new()
		glaze.vertex_color_use_as_albedo=true
		glaze.albedo_color=Color(.54,.49,.43)
		glaze.cull_mode=BaseMaterial3D.CULL_DISABLED
		glaze.roughness=.48

static func restore(prop:MeshInstance3D):
	if prop==null or not prop.has_meta("simple_bowl"):return
	var old=prop.get_meta("simple_bowl")
	prop.mesh=old[0]
	prop.material_override=old[1]
	prop.remove_meta("simple_bowl")
	for part in prop.get_children():part.show()

static func hold(prop:MeshInstance3D,body,release:=0.,empty:=false):
	var drink=body.activity=="drink"
	var key:Variant="empty" if empty else drink
	prepare(drink,empty)
	if not prop.has_meta("simple_bowl"):
		prop.set_meta("simple_bowl",[prop.mesh,prop.material_override])
		for part in prop.get_children():part.hide()
	if prop.mesh!=models[key]:
		prop.mesh=models[key]
		prop.material_override=glaze
	var center:Vector3=(body.palm(0)+body.palm(1))*.5
	var axes:Basis=body.global_basis*body.bowl_axes()
	var grip=Transform3D(axes,center+axes.y*.031)
	prop.global_transform=grip.interpolate_with(prop.global_transform,release) if release>0. else grip
