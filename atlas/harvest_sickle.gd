extends RefCounted
## The origin lies inside the gripping hand. Both populations use this
## coordinate frame for the timber haft and the inward-facing bevel.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const TIP=Vector3(-.278,0.,-.22)
const HEEL=Vector3(.0,0.,-.34)
static var shared:ArrayMesh
static var iron:StandardMaterial3D

static func mesh()->ArrayMesh:
	if shared!=null:return shared
	var b=Builder.new()
	b.tube(Vector3.BACK*.078,Vector3.FORWARD*.322,.019,.015,Color("81512d"),12)
	for i in 8:
		var z=-.066+.017*i
		b.tube(Vector3.BACK*z,Vector3.BACK*(z+.013),.020,.020,Color("ab8047") if i%2 else Color("a57842"),12)
	b.tube(Vector3.FORWARD*.264,Vector3.FORWARD*.332,.018,.019,Color("534a3e"),12)
	# Sweep a tapered cross-section along the steel spine.
	var last=[]
	for i in 21:
		var u=i/20.
		var a=lerpf(-.65,1.47,u)
		var radial=Vector3(-sin(a),0,-cos(a))
		var spine=Vector3(-.101,0,-.194)+radial*.179
		var width=.054*pow(1.-u,.61)+.001
		var lip=spine-radial*width
		var line=[spine+Vector3.UP*.005,lip+radial*width*.24+Vector3.UP*.003,lip,lip+radial*width*.24-Vector3.UP*.003,spine-Vector3.UP*.005]
		if i>0:
			for j in 5:
				var k=(j+1)%5
				var tint=Color("c0bca7") if j in [1,2] else Color("575950") if j==4 else Color("83877f")
				b.tri(last[j],last[k],line[j],tint)
				b.tri(last[k],line[k],line[j],tint)
		last=line
	shared=b.finish()
	iron=StandardMaterial3D.new()
	iron.vertex_color_use_as_albedo=true
	iron.vertex_color_is_srgb=true
	iron.cull_mode=BaseMaterial3D.CULL_DISABLED
	iron.roughness=.56
	shared.surface_set_material(0,iron)
	return shared

static func hold(body,tool:Node3D):
	var frame=body.global_basis.orthonormalized()
	var axis=frame*body.sickle_axis.normalized()
	var axes=Basis.looking_at(axis,frame.y)
	tool.global_transform=Transform3D(axes,body.sickle_grip())
