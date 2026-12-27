extends Skeleton3D
## Short coats and ankle-length skirts share the same fitted bodice. The
## lower panels have free motion bounded by the wearer's moving legs.
const Wardrobe=preload("res://atlas/wardrobe.gd")
const SIDES=16
const TOP=.932
const PELVIS=Vector3(0.,.905,0.)
const SPINE=Vector3(0.,1.02,0.)
const CHEST=Vector3(0.,1.217,0.)
const FIRST=3
static var fitted={}
static var bindings={}
static var underlay={}
var lower_layers=[]
var original_layers=[]
var bottom:float
var rows:int
var heights=PackedFloat32Array()
var offsets=PackedVector3Array()
var speeds=PackedVector3Array()
var outward=PackedVector3Array()
var anchors=PackedVector3Array()
var floors=PackedFloat32Array()
var time:=-INF
var previous:=Vector3.INF
var last_speed:=Vector3.ZERO
var peak:=0.
var presses:=0
var cut:int
var awake:=false
var chest_pose:=Transform3D.IDENTITY

static func fit(actor:Node3D):
	var costume=actor.get_node("Attire")
	var rig=costume.get_node_or_null("Drape")
	if rig:return rig
	rig=new()
	rig.name="Drape"
	costume.add_child(rig)
	var id=costume.get_meta("pattern",Wardrobe.decode(actor.get_meta("outfit"))[0])
	rig.pattern(id)
	for mesh in costume.get_children():
		if mesh is MeshInstance3D and mesh.position.is_zero_approx():
			mesh.mesh=rig.sew(mesh.mesh)
			mesh.skin=bindings[id]
			mesh.skeleton=NodePath("../Drape")
			mesh.extra_cull_margin=.5
	return rig

func joint(label:String,parent:int,position_:Vector3):
	var j=add_bone(label)
	if parent>=0:set_bone_parent(j,parent)
	set_bone_rest(j,Transform3D(Basis.IDENTITY,position_))

func pattern(id:int):
	cut=id
	bottom=Wardrobe.ROAD_PROPORTIONS.x if cut==Wardrobe.ROAD_CUT else Wardrobe.PROPORTIONS[cut].x
	rows=maxi(2,ceili((TOP-bottom)/.145))
	var rings=Wardrobe.cut_meshes(cut).panels
	joint("Pelvis",-1,PELVIS)
	joint("Spine",0,SPINE-PELVIS)
	joint("Chest",1,CHEST-SPINE)
	for j in rows:
		var height=lerpf(bottom,TOP,j/float(rows))
		heights.append(height)
		var r=Wardrobe.torso_radii(height,rings)
		for h in SIDES:
			var a=h*TAU/SIDES
			var point=Vector3(r.x*cos(a),height,r.y*sin(a))
			joint("Panel_%d_%d"%[j,h],0,point-PELVIS)
			anchors.append(point)
			outward.append(Vector3(cos(a)/r.x,0.,sin(a)/r.y).normalized())
	reset_bone_poses()
	if not bindings.has(id):
		var skin=Skin.new()
		for i in get_bone_count():skin.add_bind(i,get_bone_global_rest(i).affine_inverse())
		bindings[id]=skin
	offsets.resize(anchors.size())
	speeds.resize(anchors.size())
	floors.resize(anchors.size())

# Four nearby panel samples share a vertex. Hem facings and the main garment
# use identical angular coordinates, including across the back seam.
func sew(source:Mesh):
	var key=[cut,source.get_instance_id()]
	if fitted.has(key):return fitted[key]
	var a=source.surface_get_arrays(0)
	var points:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var indices=PackedInt32Array()
	var weights=PackedFloat32Array()
	var free=PackedVector2Array()
	indices.resize(points.size()*4)
	weights.resize(points.size()*4)
	free.resize(points.size())
	var rings=Wardrobe.cut_meshes(cut).panels
	for i in points.size():
		var v=points[i]
		var base=4*i
		free[i]=Vector2(1.,.015)
		if v.y>=TOP:
			var back=smoothstep(TOP,1.148,v.y)
			var chest=smoothstep(1.135,1.312,v.y)
			indices[base+1]=1
			indices[base+2]=2
			weights[base]=1.-back
			weights[base+1]=back-chest
			weights[base+2]=chest
			continue
		var r=Wardrobe.torso_radii(v.y,rings)
		var az=fposmod(atan2(v.z/r.y,v.x/r.x)*SIDES/TAU,SIDES)
		var level=clampf(inverse_lerp(bottom,TOP,v.y),0.,1.)*rows
		var u=floori(az)
		var j=floori(level)
		for k in 4:
			var row=j+(k>>1)
			var h=(u+(k&1))%SIDES
			indices[base+k]=0 if row>=rows else FIRST+row*SIDES+h
			var mix_x=az-u if (k&1) else 1.-(az-u)
			weights[base+k]=mix_x*(level-j if k>=2 else 1.-(level-j))
	a[Mesh.ARRAY_BONES]=indices
	a[Mesh.ARRAY_WEIGHTS]=weights
	a[Mesh.ARRAY_TEX_UV2]=free
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	fitted[key]=mesh
	return mesh

# Beneath a longer garment the trouser folds compress against the shin
# and knee. The exposed section keeps the original width and ankle seam.
func tuck_panel(arrays:Array):
	var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var at=v[i].y+.65
		var envelope=smoothstep(bottom-.029,bottom+.043,at)*(1.-smoothstep(.53,.79,at))
		var fold=.173*envelope
		v[i]=Vector3(v[i].x*(1.-fold),v[i].y,v[i].z*(1.-fold))
	arrays[Mesh.ARRAY_VERTEX]=v

func tuck(legs:Array):
	if not lower_layers.is_empty() or bottom>=.70:return
	for leg in legs:
		var trousers=leg.get_node("Trousers")
		var source:ArrayMesh=trousers.mesh
		var key=[cut,source.get_instance_id()]
		if not underlay.has(key):
			var arrays=source.surface_get_arrays(0)
			tuck_panel(arrays)
			var mesh=ArrayMesh.new()
			# The knee and ankle poses are absolute surfaces. Compress them
			# inside the hem along with the rest panel and keep the track order.
			var shapes:Array[Array]=source.surface_get_blend_shape_arrays(0)
			mesh.blend_shape_mode=source.blend_shape_mode
			for i in shapes.size():
				mesh.add_blend_shape(source.get_blend_shape_name(i))
				tuck_panel(shapes[i])
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
			underlay[key]=mesh
		lower_layers.append(trousers)
		original_layers.append(source)
		trousers.mesh=underlay[key]

func untuck():
	for j in lower_layers.size():
		if is_instance_valid(lower_layers[j]):lower_layers[j].mesh=original_layers[j]
	lower_layers.clear()
	original_layers.clear()

func _exit_tree():
	untuck()

func rest():
	if not awake:return
	chest_pose=Transform3D.IDENTITY
	reset_bone_poses()
	awake=false
	untuck()
	time=-INF
	previous=Vector3.INF
	speeds.fill(Vector3.ZERO)
	offsets.fill(Vector3.ZERO)
	last_speed=Vector3.ZERO

# Horizontal sections of two tapered limb capsules in garment space.
# Work relative to the actor so a remote city keeps millimetre precision.
func contacts(gait,legs:Array):
	var to_coat=get_parent().transform.affine_inverse()
	floors.fill(-.065)
	for side in 2:
		var rig=gait.rigs[side]
		var frame=to_coat*legs[side].transform
		var hip=frame*rig.get_bone_global_pose(0).origin
		var knee=frame*rig.get_bone_global_pose(1).origin
		var ankle=frame*rig.get_bone_global_pose(2).origin
		var scale_x=frame.basis.x.length()
		var scale_z=frame.basis.z.length()
		if gait.controlled and gait.sprint>.01:
			sweep(hip,knee,ankle,scale_x,scale_z,gait.sprint)
		for j in rows:
			var y=heights[j]
			if y>hip.y+.075:continue
			var lower=y<knee.y
			var lo=ankle if lower else knee
			var hi=knee if lower else hip
			var fraction=clampf((y-lo.y)/maxf(.02,hi.y-lo.y),0.,1.)
			var center=lo.lerp(hi,fraction)
			var radius=lerpf(.057,.093,fraction) if lower else lerpf(.093,.111,smoothstep(.0,.55,fraction))
			# The gathered cuff stands proud of the shin. Include the folded
			# cloth and its pressure pose when the leg lifts into a long hem.
			if lower:
				radius+=(.012+.0054*gait.ankle_pressure[side])*(1.-smoothstep(.25,.74,fraction))
			if y>hip.y:radius*=sqrt(maxf(.0,1.-pow((y-hip.y)/.075,2.)))
			var slope=clampf(Vector2(hi.x-lo.x,hi.z-lo.z).length()/maxf(.04,hi.y-lo.y),0.,.82)
			var clearance=radius*sqrt(1.+slope*slope)+.013+.005*(1.-smoothstep(.38,.54,y))
			for h in SIDES:
				var i=j*SIDES+h
				var n=outward[i]
				var breadth=Vector2(n.x*scale_x,n.z*scale_z).length()
				var stop=n.dot(center-anchors[i])+breadth*clearance
				floors[i]=maxf(floors[i],stop)


# With the heel tucked up the shin can be nearly horizontal and a single
# interpolated centre per ring misses the outer knee. Sweep both shafts and
# project their cross-sections onto the nearest cloth bands.
func sweep(hip:Vector3,knee:Vector3,ankle:Vector3,sx:float,sz:float,push:float):
	for k in 15:
		var f=absf(k-7.)/7.
		var c=knee.lerp(hip if k>=7 else ankle,f)
		var r=lerpf(.084,.110 if k>=7 else .056,f)
		var allowance=.024*push
		var radius=r+allowance
		for j in rows:
			var y=heights[j]
			var delta=absf(c.y-y-.016)
			if delta>radius+.069:continue
			var dy=maxf(0.,delta-.069)
			var spread=sqrt(maxf(.0,radius*radius-dy*dy))
			for h in SIDES:
				var i=j*SIDES+h
				var n=outward[i]
				var limit=n.dot(c-anchors[i])+spread*Vector2(n.x*sx,n.z*sz).length()
				if limit>floors[i]:floors[i]=lerpf(floors[i],limit,push)

func drive(gait,legs:Array,t:float):
	var dt=t-time
	if dt==0.:return
	tuck(legs)
	var coat:Node3D=get_parent()
	var xform=coat.global_transform
	var reset=dt>.20 or dt<0. or not previous.is_finite() or previous.distance_to(xform.origin)>.55
	var velocity=Vector3.ZERO if reset else (xform.origin-previous)/maxf(.001,dt)
	var acceleration=Vector3.ZERO if reset else (velocity-last_speed)/maxf(.001,dt)
	last_speed=velocity
	previous=xform.origin
	awake=true
	time=t
	contacts(gait,legs)
	var inv=xform.basis.inverse()
	var breeze=Wardrobe.cloth_wind
	var wet=Wardrobe.cloth_wet
	var force=inv*(Vector3(breeze.x,0.,breeze.y).limit_length(10.)*1.4*(1.-wet*.62)-velocity*5.2-acceleration.limit_length(9.)*.59)
	# Transmit compressive contact to the next ring rather than leaving
	# a sharp crease at a single control point on a bent knee.
	var raw=floors.duplicate()
	for j in rows:
		for h in SIDES:
			var i=j*SIDES+h
			var spread=.21*(raw[j*SIDES+(h+1)%SIDES]+raw[j*SIDES+(h+SIDES-1)%SIDES])
			spread+=.27*(raw[i-SIDES] if j else raw[i])+.27*(raw[i+SIDES] if j<rows-1 else -.045)
			floors[i]=maxf(raw[i],spread-.001)
	var steps=1 if reset else ceili(dt*60.)
	var step=1./60. if reset else dt/steps
	var damp=exp(-(14.+wet*6.)*step)
	for j in rows:
		var loose=clampf((TOP-heights[j])*1.48,.10,1.)
		for h in SIDES:
			var i=j*SIDES+h
			var n=outward[i]
			# The warp is stiffer across the sewn side seams. Redirect
			# pressure along the step without losing clearance normal to
			# the leg. This keeps a running robe from flaring like a cone.
			var response=n
			if gait.controlled and absf(n.z)>.08:
				response.x*=.085
				response/=maxf(.001,response.dot(n))
			var disp=offsets[i]
			var v=speeds[i]
			var motion=force*loose
			var pressure=0.
			if floors[i]>.0:presses+=1
			if reset:
				disp=response*maxf(.0,floors[i])
				v=Vector3.ZERO
			var prior=offsets[j*SIDES+(h+SIDES-1)%SIDES]
			var following=offsets[j*SIDES+(h+1)%SIDES]
			var anchor=Vector3.ZERO if j+1==rows else offsets[i+SIDES]
			var neighbor=prior+following+anchor
			for k in steps:
				v+=(motion-disp*179.+(neighbor-disp*3.)*41.)*step
				if gait.controlled:v.x*=exp(-11.*step)
				v*=damp
				disp+=v*step
				pressure=floors[i]-n.dot(disp)
				if pressure>0.:
					disp+=pressure*response
					v-=minf(v.dot(n),0.)*response
				# Lift a pushed fold by the length lost to its horizontal arc.
				disp.y=clampf(.45*Vector2(disp.x,disp.z).length_squared()/maxf(.13,TOP-heights[j]),.0,.085)
				disp=disp.limit_length(.37)
			peak=maxf(peak,disp.length())
			offsets[i]=disp
			speeds[i]=v
			set_bone_pose_position(FIRST+i,anchors[i]-PELVIS+disp)

# Return the same rest-to-pose transforms used by the skin so the neck
# and both arm roots follow the stitching at the shoulder seam.
func posture(hip:Vector3,back:Vector3,breast:Vector3,inhalation:float):
	var pelvis=Quaternion.from_euler(hip)
	set_bone_pose_rotation(0,pelvis)
	set_bone_pose_rotation(1,Quaternion.from_euler(back))
	set_bone_pose_rotation(2,Quaternion.from_euler(breast))
	set_bone_pose_position(2,CHEST-SPINE+Vector3(0.,inhalation,-.58*inhalation))
	# Drape constraints are in the garment frame. Compensate for the hip
	# rotation on the free section, leaving the sewn waist attached.
	var counter=pelvis.inverse()
	for i in anchors.size():
		set_bone_pose_position(FIRST+i,counter*(anchors[i]-PELVIS+offsets[i]))
		set_bone_pose_rotation(FIRST+i,counter)
	var suit=get_parent().transform
	var chest=suit*(get_bone_global_pose(2)*bindings[cut].get_bind_pose(2))*suit.affine_inverse()
	chest_pose=chest
	var spine=suit*(get_bone_global_pose(1)*bindings[cut].get_bind_pose(1))*suit.affine_inverse()
	return [spine,chest]
