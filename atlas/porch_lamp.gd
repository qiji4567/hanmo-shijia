extends RefCounted
## One oil dish on a turned stand at the street side of a shared supper.
## Mesh, flame and the local shadow light all use the same point on the rim.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const WICK=Vector3(.084,1.255,.01)
const BRONZE=Color("#8b6434")
const PATINA=Color("#515548")
const BRASS=Color("#c09959")
static var stand:ArrayMesh

static func shape():
	if stand!=null:return stand
	var b=Builder.new()
	# Foot, stem, drip tray, neck and oil bowl.
	var profile=[
		Vector2(.17,-.009),Vector2(.168,.024),Vector2(.134,.039),Vector2(.12,.068),
		Vector2(.061,.114),Vector2(.052,.13),Vector2(.042,.139),Vector2(.029,.177),
		Vector2(.018,.522),Vector2(.025,.532),Vector2(.026,.56),Vector2(.019,.575),
		Vector2(.017,.856),Vector2(.055,.886),Vector2(.102,.904),Vector2(.104,.918),
		Vector2(.098,.919),Vector2(.087,.91),Vector2(.03,.905),Vector2(.021,.933),
		Vector2(.027,1.092),Vector2(.041,1.114),Vector2(.049,1.147),Vector2(.112,1.188),
		Vector2(.114,1.201),Vector2(.105,1.201),Vector2(.101,1.189),Vector2(.062,1.172)]
	for i in range(1,profile.size()):
		var a:Vector2=profile[i-1]
		var c:Vector2=profile[i]
		var color=BRASS if i in [2,5,10,15,16,24,25] else (PATINA if i in [3,6,8,11,13,20,22] else BRONZE)
		b.tube(Vector3.UP*a.y,Vector3.UP*c.y,a.x,c.x,color,20)
	b.ellipsoid(Vector3.UP*1.178,Vector3(.093,.005,.093),Color("#392617"),16)
	b.tube(Vector3(.079,1.18,.01),WICK-Vector3.UP*.031,.008,.006,Color("#231711"))
	stand=b.finish()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.metallic=.48
	mat.roughness=.4
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	stand.surface_set_material(0,mat)
	return stand

static func place(parent,site,land)->Transform3D:
	var frame:Transform3D=site.porch.translated_local(Vector3(-1.99,0.,1.67))
	frame.origin.y=land.height_at(frame.origin.x,frame.origin.z)
	var holder=MeshInstance3D.new()
	holder.mesh=shape()
	holder.transform=frame
	holder.visibility_range_end=48.
	# Near plane of the emitter intersects the lip. Avoid a detached black
	# disk across the entire paving by excluding only the tiny fixture.
	holder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(holder)
	site.lamp_stand=holder
	return Transform3D(frame.basis.scaled_local(Vector3(.61,.88,.61)),frame*WICK)
