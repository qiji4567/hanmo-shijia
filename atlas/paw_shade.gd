extends MultiMeshInstance3D
## One soft occlusion batch per visible herd. Never bake this into grass
## tracks: a lifted paw should lose its shadow but keep its footprint.
const Rig=preload("res://atlas/woodland_rig.gd")
const Wader=preload("res://atlas/wader_rig.gd")
const RANGE:=36.
var used:=0

func _init():
	name="GroundContact"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material:=ShaderMaterial.new()
	material.shader=preload("res://atlas/paw_shade.gdshader")
	material_override=material
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.mesh=PlaneMesh.new()

func add_patch(point:Vector3,x:Vector3,z:Vector3,alpha:float):
	if alpha<.005:return
	multimesh.set_instance_transform(used,Transform3D(Basis(x,Vector3.UP,z),point))
	multimesh.set_instance_color(used,Color(1.,1.,1.,alpha))
	used+=1

func refresh(groups:Array,eye:Vector3,height_at:Callable=Callable(),birds:Array=[]):
	var limit:=3*birds.size()
	for group in groups:limit+=group.size()*7
	if multimesh.instance_count<limit:multimesh.instance_count=limit
	used=0
	for group in groups:
		for animal:Dictionary in group:
			if not animal.has("rig") or not animal.rig.visible:continue
			var body:Node3D=animal.body
			var dist:=eye.distance_squared_to(body.position)
			if dist>=RANGE*RANGE:continue
			project_animal(animal,1.-smoothstep(22.,RANGE,sqrt(dist)),height_at)
	for bird:Dictionary in birds:
		if not bird.has("rig") or not bird.rig.visible:continue
		var body:Node3D=bird.body
		var distance:=body.position.distance_to(eye)
		if distance<15.:project_bird(body,bird.rig,1.-smoothstep(9.,15.,distance),height_at)
	multimesh.visible_instance_count=used
	visible=used>0

func project_animal(animal:Dictionary,fade:float,height_at:Callable):
	var body:Node3D=animal.body
	var rig:Rig=animal.rig
	var size:=body.scale.y
	var centre:Vector3=body.position if animal.get("alive",true) else animal.fallen_at
	var fwd:=body.basis.x.normalized()
	var side:=fwd.cross(Vector3.UP)
	var p:=Vector2(centre.x,centre.z)
	var base:=0.
	if height_at.is_valid():
		base=height_at.call(p)
		fwd.y=(float(height_at.call(p+Vector2(fwd.x,fwd.z)*.51))-base)/.51
		side.y=(float(height_at.call(p+Vector2(side.x,side.z)*.35))-base)/.35
	centre.y=base+.008
	var low:=1. if not animal.get("alive",true) else clampf((base-body.position.y)/(.40*size),0.,1.)
	add_patch(centre-fwd*.073*size,fwd*.92*size,side*(.45+.16*low)*size,fade*(.24+.31*low))
	if not animal.get("alive",true):return
	# A low flank and the folded forequarters rest on different points
	# of a sloping bed. Follow their bones instead of darkening the
	# space between them at a fixed height above the terrain.
	var settled:=smoothstep(.29,.98,low)
	if settled>.01:
		for joint in [Rig.PELVIS,Rig.RIBS]:
			var haunch:bool=joint==Rig.PELVIS
			var spot:=body.transform*rig.get_bone_global_pose(joint).origin
			spot+=fwd*size*(.054 if haunch else .085)
			var at:=Vector2(spot.x,spot.z)
			spot.y=(float(height_at.call(at)) if height_at.is_valid() else base)+.009
			var width:float=(.345 if haunch else .309)*size
			add_patch(spot,fwd*.52*size,side*width,settled*.62*fade)
	for j in 4:
		var ankle:=rig.get_bone_global_pose(Rig.LEGS+Rig.JOINTS*j+3)
		var foot:=body.transform*rig.sole_point(ankle)
		var ground:=0.
		if height_at.is_valid():ground=height_at.call(Vector2(foot.x,foot.z))
		var lift:=clampf((foot.y-ground)/size,0.,.16)
		var shadow:=1.-smoothstep(.005,.15,lift)
		foot.y=ground+.006
		var width:float=(.123 if rig.wolf else .092)+lift*.6
		add_patch(foot,fwd*(width+.058)*size,side*width*size,.63*shadow*fade)


func project_bird(body:Node3D,rig:Wader,fade:float,height_at:Callable):
	var p:=Vector2(body.position.x,body.position.z)
	var base:float=height_at.call(p) if height_at.is_valid() else 0.
	var altitude:=body.position.y-base
	if altitude>.85:return
	var x:=body.basis.x
	var z:=body.basis.z
	x.y=0.
	z.y=0.
	if height_at.is_valid():
		x.y=(float(height_at.call(p+Vector2(x.x,x.z)*.21))-base)/.21
		z.y=(float(height_at.call(p+Vector2(z.x,z.z)*.12))-base)/.12
	var centre:=Vector3(p.x,base+.005,p.y)
	add_patch(centre,x*.36,z*.22,fade*.29*(1.-smoothstep(.32,.85,altitude)))
	for id in [Wader.FOOT_L,Wader.FOOT_R]:
		var toes:=body.transform*(rig.get_bone_global_pose(id)*Vector3(.025,-.005,0.))
		var y:float=height_at.call(Vector2(toes.x,toes.z)) if height_at.is_valid() else base
		var weight:=1.-smoothstep(.004,.055,toes.y-y)
		toes.y=y+.003
		add_patch(toes,x*.099,z*.053,fade*.62*weight)
