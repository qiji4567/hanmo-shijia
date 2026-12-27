extends MultiMeshInstance3D
## A separate hand lead on the driver's side of the bridle. The existing
## traces from bit to shaft remain part of the draft animal's skin.
const LINKS=14
const RAD=.009
const LOOSE=8
var tail_tip:=Vector3.ZERO
var tail_speed:=Vector3.ZERO
var last_dt:=0.
var chain=PackedVector3Array()
var previous=PackedVector3Array()
var anchor:=Vector3.ZERO
var grip:=Vector3.ZERO
var pitch:=0.
var last_world=Vector3.INF
var last_velocity=Vector3.ZERO

func _init():
	var cord=CylinderMesh.new()
	cord.height=1.
	cord.top_radius=RAD
	cord.bottom_radius=RAD
	cord.radial_segments=7
	cord.rings=0
	var skin=StandardMaterial3D.new()
	skin.albedo_color=Color("825330")
	skin.roughness=.84
	cord.material=skin
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.mesh=cord
	multimesh.instance_count=LINKS+1+LOOSE
	chain.resize(LINKS+1)
	previous.resize(LINKS+1)
	hide()

func take(party):
	var rig=party.draft
	# The animal's -Z cheek is next to the escort after the -90° turn.
	var muzzle=Vector3(1.239,1.628,0.) if party.donkey else Vector3(1.318,1.69,0.)
	var link=muzzle+Vector3(-.156,.058,-.122)-rig.points[rig.HEAD]
	var ring=rig.get_bone_global_pose(rig.HEAD)*link
	anchor=to_local(rig.to_global(ring))
	party.detailed.lead_point=party.detailed.to_local(to_global(anchor))
	party.detailed.activity="lead_cart"

func segment(i:int,a:Vector3,b:Vector3):
	var v=b-a
	var axis=v.normalized()
	var x=axis.cross(Vector3.RIGHT if absf(axis.y)>.9 else Vector3.UP).normalized()
	var z=x.cross(axis)
	multimesh.set_instance_transform(i,Transform3D(Basis(x,v+axis*.006,z),(a+b)*.5))

func fit(party,dt:float):
	var body=party.detailed
	var hand=body.rig.get_bone_global_pose(body.limbs[0]+3)
	grip=to_local(body.to_global(hand*body.LEAD_CENTER))
	var along=(body.basis*hand.basis.z).normalized()
	var end=grip+along*.052
	var now=global_position
	var reset=not visible or dt<=0. or dt>.135 or now.distance_to(last_world)>1.4
	var span=end.distance_to(anchor)
	# Feed slack through the hand as the animal drops its head to drink.
	var length=maxf(span+.024,.68 if party.donkey else .81)
	var prior_pitch=pitch
	pitch=length/LINKS
	if reset:
		# Equal chord lengths at first appearance, including a sloped lead.
		var chord=(end-anchor).normalized()
		var sag=Vector3.DOWN.slide(chord).normalized()
		if sag.is_zero_approx():sag=Vector3.RIGHT
		var lo=.001
		var hi=PI
		for k in 16:
			var half=(lo+hi)*.5
			if pitch*sin(half)/sin(half/LINKS)>span:lo=half
			else:hi=half
		var radius=pitch/(2.*sin(hi/LINKS))
		for i in LINKS+1:
			var a=hi*(2.*i/LINKS-1.)
			chain[i]=(anchor+end)*.5+radius*(chord*sin(a)+sag*(cos(a)-cos(hi)))
		chain[0]=anchor
		chain[LINKS]=end
		previous=chain.duplicate()
		last_velocity=Vector3.ZERO
		tail_tip=grip+Vector3.DOWN*.29
		tail_speed=Vector3.ZERO
		last_dt=0.
	else:
		var velocity=(now-last_world)/dt
		var local=global_basis.inverse()
		var wind=party.coat_wind
		var force=local*(Vector3(.25*wind.x,-9.81,.25*wind.y)+(last_velocity-velocity).limit_length(.23)/dt)
		last_velocity=velocity
		var steps=clampi(ceili(dt*72.),1,10)
		var h=dt/steps
		for k in steps:
			var fraction=(k+1.)/steps
			var spacing=lerpf(prior_pitch,pitch,fraction)
			var inertial=exp(-3.2*h)*clampf(h/maxf(.001,last_dt),.3,2.)
			last_dt=h
			var left=previous[0].lerp(anchor,fraction)
			var right=previous[LINKS].lerp(end,fraction)
			for i in range(1,LINKS):
				var p=chain[i]
				chain[i]=p+(p-previous[i])*inertial+force*h*h
				previous[i]=p
			var extended=left.distance_to(right)>spacing*LINKS*.9
			for iteration in (18 if extended else 9):
				chain[0]=left
				chain[LINKS]=right
				for i in LINKS:
					var j=i if iteration%2==0 else LINKS-i-1
					var delta=chain[j+1]-chain[j]
					var correction=(delta-delta.normalized()*spacing)*1.23
					if j>0:chain[j]+=correction*(1. if j==LINKS-1 else .5)
					if j<LINKS-1:chain[j+1]-=correction*(1. if j==0 else .5)
			tail_speed+=(force-6.*tail_speed)*h
			var from=tail_tip
			var attach=right-along*.117
			var drop=tail_tip+tail_speed*h-attach
			tail_tip=attach+drop.normalized()*.229
			tail_speed=(tail_tip-from)/h
	previous[0]=anchor
	previous[LINKS]=end
	last_world=now
	for i in LINKS:segment(i,chain[i],chain[i+1])
	var tail=grip-along*.064
	segment(LINKS,end,tail)
	var control=tail-along*.061+Vector3.DOWN*.028
	var point=tail
	for k in LOOSE:
		var t=(k+1.)/LOOSE
		var next=tail.lerp(control,t).lerp(control.lerp(tail_tip,t),t)
		segment(LINKS+1+k,point,next)
		point=next
	show()
