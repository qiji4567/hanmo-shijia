extends RefCounted
## Integrate two short constrained pendulums in world space. A single
## head-local rotation moves each jade bead and its link together.
const Rest=Vector3(.004,-.061,.003)
var previous=[Vector3.INF,Vector3.INF]
var velocity=[Vector3.ZERO,Vector3.ZERO]
var points=[Vector3.ZERO,Vector3.ZERO]
var turns=[Basis.IDENTITY,Basis.IDENTITY]
var metal=[]
var last:=-1.

static func anchor(side:int):
	return Vector3(side*.083,.085,.019)

func fit(mesh:MeshInstance3D):
	for j in mesh.mesh.get_surface_count():
		var label=mesh.mesh.surface_get_material(j).resource_name
		if label not in ["wood","Metal"]:continue
		var material=mesh.get_surface_override_material(j).duplicate()
		if label=="wood":material.set_shader_parameter("mode",6)
		material.set_shader_parameter("ear_jewels",true)
		mesh.set_surface_override_material(j,material)
		metal.append(material)

func step(t:float,head:Transform3D,wind:Vector3):
	var dt=t-last
	if dt==0.:return
	var reset=last<0. or dt>.13 or dt<0.
	last=t
	var inv=head.affine_inverse()
	for j in 2:
		var side=2*j-1
		var pivot=head*anchor(side)
		var rest=Rest*Vector3(side,1.,1.)
		var length=(head.basis*rest).length()
		if reset or previous[j].distance_squared_to(pivot)>.09:
			points[j]=pivot+Vector3.DOWN*length
			velocity[j]=Vector3.ZERO
			previous[j]=pivot
		else:
			var count=ceili(dt*136.)
			var h=dt/count
			for k in count:
				var p=previous[j].lerp(pivot,(k+1.)/count)
				var old=points[j]
				var v=velocity[j]+(Vector3.DOWN*9.81+wind.limit_length(4.)*.11)*h
				var next=old+v*h
				# Keep the bead on the outside of the cheek when turning.
				var local=inv.basis*(next-p)
				local.x=side*maxf(.0008,side*local.x)
				local.y=minf(-.026,local.y)
				var axis=(head.basis*local).normalized()
				points[j]=p+axis*length
				velocity[j]=((points[j]-old)/h).limit_length(2.8)*exp(-h*4.25)
		previous[j]=pivot
		var relative=inv.basis*(points[j]-pivot)
		relative.x=side*maxf(.0008,side*relative.x)
		turns[j]=Basis(Quaternion(rest.normalized(),relative.normalized()))
		for material in metal:
			material.set_shader_parameter("drop_left" if j==0 else "drop_right",turns[j])
