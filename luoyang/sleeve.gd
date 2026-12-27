extends RefCounted
## Damped sleeve tip in world coordinates. The wrist and the elbow are
## anchors, while the wide portion of the forearm can lag behind them.
const STEP=1./90.
var last:=Vector3.INF
var velocity:=Vector3.ZERO
var shift:=Vector3.ZERO
var rate:=Vector3.ZERO
var materials:Array[ShaderMaterial]=[]
var contacts:=0
var pressure:=0.

# A tapered elliptical torso in skeleton coordinates. Correct the free
# fabric only. The elbow, cuff seam and wrist retain their skin weights.
func contact(body,bone:int,low:Vector3,high:Vector3,dt:float):
	var arm=body.rig.get_bone_global_pose(bone)
	var offset=body.global_basis.inverse()*shift
	var compression=0.
	for sample in [.092,.157,.206]:
		var point=arm*Vector3(0,-sample,0)+offset
		var u=clampf((point.y-low.y)/maxf(.1,high.y-low.y),0.,1.)
		var center=low.lerp(high,u)
		var radius=Vector3(.245+.031*u,.235,.211+.012*u)
		var rel=(point-center)/radius
		var d=rel.length()
		if d>=1. or d<.0001:continue
		var outward=(rel/radius).normalized()
		var push=minf((1.-d)*.213,.044)
		offset=(offset+outward*push).limit_length(.052)
		compression=maxf(compression,push/.044)
		var normal=(body.global_basis*outward).normalized()
		rate-=normal*minf(0.,rate.dot(normal))
		contacts+=1
	shift=body.global_basis*offset
	pressure=lerpf(pressure,compression,1.-exp(-dt*18.))


func fit(node:MeshInstance3D):
	for i in node.mesh.get_surface_count():
		var m:ShaderMaterial=node.get_surface_override_material(i).duplicate()
		node.set_surface_override_material(i,m)
		materials.append(m)

func reset(at:Vector3):
	last=at
	shift=Vector3.ZERO
	rate=Vector3.ZERO
	velocity=Vector3.ZERO

func integrate(dt:float,at:Vector3,along:Vector3,breeze:Vector3):
	if last==Vector3.INF or dt>.13 or at.distance_squared_to(last)>.42:
		reset(at)
		return
	if dt<.0001:return
	var speed=(at-last)/dt
	last=at
	var change=(speed-velocity)*(1.-exp(-dt*23.))
	velocity+=change
	var force=Vector3.DOWN*5.9+breeze*.66-(change/dt).limit_length(22.)*.56
	# Keep compression along the arm modest so the opening never retreats
	# behind the wrist, while allowing perpendicular swing.
	force-=along*force.dot(along)*.81
	var remaining=dt
	while remaining>.00001:
		var step=minf(STEP,remaining)
		rate+=(force-204.*shift-15.2*rate)*step
		shift=(shift+rate*step).limit_length(.047)
		remaining-=step

func simulate(body:Node3D,bone:int,dt:float,breeze:Vector3):
	var forearm=body.global_transform*body.rig.get_bone_global_pose(bone)
	var axis=-forearm.basis.y.normalized()
	integrate(dt,forearm*Vector3(0,-.192,0),axis,breeze)
	var low=body.rig.get_bone_global_pose(body.rig.HIPS).origin
	var high=body.rig.get_bone_global_pose(body.rig.CHEST)*(Vector3.UP*.099)
	contact(body,bone,low,high,dt)
	var local=body.global_basis.inverse()*shift
	for m in materials:
		m.set_shader_parameter("sleeve_shift",local)
		m.set_shader_parameter("sleeve_low",low)
		m.set_shader_parameter("sleeve_high",high)
		m.set_shader_parameter("sleeve_pressure",pressure)
