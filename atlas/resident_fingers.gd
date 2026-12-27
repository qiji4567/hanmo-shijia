extends Skeleton3D
## Reuse each citizen's skin material, including kitchen flour. Bone positions
## are in the original hand's rest frame. One weighted mesh per side.
const GRIP=Vector3(0.,-.060,.041)
const LENGTHS=[.061,.066,.061,.046,.066]
const WIDTHS=[.0094,.0099,.0088,.0078,.0145]
const OFFSETS=[-.027,-.009,.009,.026]
const NAMES=["Index","Middle","Ring","Little","Thumb"]
const JOINTS=[0.,.38,.71]
static var meshes={}
static var skins={}
var side:int
var curl:=-1.
var hand:MeshInstance3D

static func knuckle(s:int,f:int)->Vector3:
	if f==4:return Vector3(-s*.033,-.023,.003)
	return Vector3(s*OFFSETS[f],-.071+.005*absf(f-1.),-.001)

static func axis(s:int,f:int)->Vector3:
	if f==4:return Vector3(-s*.83,-.55,.28).normalized()
	return Vector3(s*OFFSETS[f]*.72,-1.,.065).normalized()

static func shape(s:int):
	var origins=[]
	var axes=[]
	for f in 5:
		origins.append(knuckle(1,f))
		axes.append(axis(1,f))
	return preload("res://atlas/hand_surface.gd").new().build(s,origins,axes,LENGTHS,WIDTHS,JOINTS)

static func fit(wrist:Node3D,s:int):
	var existing=wrist.get_node_or_null("Knuckles")
	if existing:return existing
	var rig=new()
	rig.name="Knuckles"
	rig.side=s
	rig.add_bone("Palm")
	rig.set_bone_rest(0,Transform3D.IDENTITY)
	for f in 5:
		for j in 3:
			var i=rig.add_bone(NAMES[f]+str(j+1))
			rig.set_bone_parent(i,0 if j==0 else i-1)
			var offset=knuckle(s,f) if j==0 else axis(s,f)*LENGTHS[f]*(JOINTS[j]-JOINTS[j-1])
			rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,offset))
	rig.reset_bone_poses()
	wrist.add_child(rig)
	if not meshes.has(s):
		meshes[s]=shape(s)
		var skin=Skin.new()
		for i in rig.get_bone_count():skin.add_bind(i,rig.get_bone_global_rest(i).affine_inverse())
		skins[s]=skin
	rig.hand=wrist.get_child(0)
	rig.hand.mesh=meshes[s]
	rig.hand.skeleton=NodePath("../Knuckles")
	rig.hand.skin=skins[s]
	rig.hand.extra_cull_margin=.13
	preload("res://atlas/forearm_twist.gd").fit(wrist,s)
	return rig

# Saddle joint, then the three opposed rays of a relaxed thumb, a pole
# grip, contact with a worktop, and the finer pinch used for a spoon.
# The small slide across the thenar pad keeps the thumb outside the palm.
const THUMB=[
	[Vector3(-.033,-.023,.003),Vector3(-.83,-.55,.28),Vector3(-.49,-.78,.35),Vector3(-.32,-.79,.41)],
	[Vector3(-.033,-.02274,.00509),Vector3(-.41837,-.08719,1.00179),Vector3(.19927,-.1376,.96192),Vector3(.62104,-.6062,.50329)],
	[Vector3(-.033,-.023,.00292),Vector3(-.8315,-.53454,.192),Vector3(-.55609,-.81136,.27358),Vector3(-.32984,-.9401,.05939)],
	[Vector3(-.032,-.024665,.008086),Vector3(-.28927,-.16184,.94336),Vector3(.8944,-.51835,.33625),Vector3(.73302,-.70682,-.48007)],
	[Vector3(-.032,-.02467,.00579),Vector3(-.18929,-.23207,.9607),Vector3(.88538,-.5331,.34395),Vector3(.75644,-.71959,-.42306)]]
static var orientations:Array=[]
static func thumb_frames():
	var rest=axis(1,4)
	var edge=Vector3(-rest.y,rest.x,.0).normalized()
	var bind=Basis(edge,-rest,rest.cross(edge)).transposed()
	for fingers in THUMB:
		var chain=[]
		for j in 3:
			var direction=fingers[j+1].normalized()
			var lateral=Vector3.DOWN.slide(direction).normalized()
			chain.append((Basis(lateral,-direction,direction.cross(lateral))*bind).get_rotation_quaternion())
		orientations.append(chain)

func oppose(which:int,amount:float,spread:=.0):
	if orientations.is_empty():thumb_frames()
	var origin=THUMB[0][0].lerp(THUMB[which][0],amount)
	origin.x*=side
	set_bone_pose_position(13,origin)
	var parent=Quaternion.IDENTITY
	for j in 3:
		var q=orientations[0][j].slerp(orientations[which][j],amount)
		q=Quaternion(q.x,side*q.y,side*q.z,q.w)
		if spread!=.0:q=Quaternion(Vector3.BACK,side*spread)*q
		set_bone_pose_rotation(13+j,parent.inverse()*q)
		parent=q

func close(amount:float):
	if is_equal_approx(amount,curl):return
	curl=amount
	for f in 4:
		var bend=[1.,1.13,1.01,.84][f]
		for j in 3:
			var angle=lerpf([.10,.15,.08][j]*(1.+f*.16),[.45,.76,.71][j]*bend,amount)
			set_bone_pose_rotation(1+3*f+j,Quaternion(Vector3.RIGHT,-angle))
	oppose(1,amount)

# Individual proximal flexions from the skinned pads at the work surface.
# As the hand bears weight the last joints extend and the fingers splay.
const PRESS=[.238881,.20694,.247815,.385578]
const SPLAY=[-.101,-.028,.048,.156]
func press_flat(pressure:=.5,drag:=.0):
	curl=3.
	for f in 4:
		var tension=clampf(pressure+(f-1.5)*drag*.081,.0,1.)
		var turns=Vector3(PRESS[f]+(.0015 if f==3 else .0003)*tension,.087+.022*tension,-.194-.047*tension)
		var spread=SPLAY[f]*(.74+.43*pressure)+drag*.039
		for j in 3:
			var q=Quaternion(Vector3.RIGHT,-turns[j])
			if j==0:q=Quaternion(Vector3.BACK,side*spread)*q
			set_bone_pose_rotation(1+3*f+j,q)
	oppose(2,1.,-.059*pressure-.042*drag)

func pinch_linen(amount:float):
	if is_equal_approx(curl,4.+amount):return
	curl=4.+amount
	for f in 4:
		var weight=amount*[1.,.93,.57,.34][f]
		for j in 3:
			var bend=lerpf([.11,.14,.04][j],SPOON_BENDS[f][j]*1.04,weight)
			set_bone_pose_rotation(1+3*f+j,Quaternion(Vector3.RIGHT,-bend))
	oppose(3,amount)

# A spoon is opposed with the pad of the thumb. Bends refer to the three
# phalanges of each finger, fitted on the deformed skin in the wrist frame.
const SPOON_GRIP=Vector3(0.,-.062,.02859)
const SPOON_RADIUS=.0091
const SPOON_BENDS=[
	Vector3(.8027,.8461,.7995),Vector3(.9658,.9056,.8606),
	Vector3(.8171,.8542,.8069),Vector3(.50,.75,.6195)
]
func hold_spoon():
	if curl==2.:return
	curl=2.
	for f in 4:
		for j in 3:
			set_bone_pose_rotation(1+3*f+j,Quaternion(Vector3.RIGHT,-SPOON_BENDS[f][j]))
	oppose(3,1.)

# A broad, flat ear is supported from underneath. Leave the index finger
# curled outside, with the thumb coming down only after the hand slides in.
func cradle_cup(amount:float):
	if is_equal_approx(curl,6.+amount):return
	curl=6.+amount
	for f in 4:
		var turn=Vector3([.42,.274,.2303,.3662][f],.097,-.162)
		var open=Vector3(.085,.07,.048)*(1.+f*.055)
		for j in 3:
			var bend=lerpf(open[j],turn[j],amount)
			set_bone_pose_rotation(1+3*f+j,Quaternion(Vector3.RIGHT,-bend))
	oppose(4,1.)
	set_bone_pose_position(13,get_bone_pose_position(13)+Vector3.BACK*(1.-amount)*.0062)
