extends MultiMeshInstance3D
## Localised, soft contact under the heel, ball and carried tool. Retains the
## directional light's cast shadow. All distances are in world metres.
static var material:ShaderMaterial
static var plane:PlaneMesh
var used:=0
var inverse:=Transform3D.IDENTITY
var strength:=1.
var rear=[.0,.0]
var fore=[.0,.0]

func fit(actor:Node3D):
	name="SoleOcclusion"
	if not plane:
		plane=PlaneMesh.new()
		material=ShaderMaterial.new()
		material.shader=preload("res://atlas/foot_shade.gdshader")
		material.render_priority=-2
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override=material
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_colors=true
	multimesh.mesh=plane
	multimesh.instance_count=7
	multimesh.visible_instance_count=0
	visibility_range_end=27.
	visibility_range_end_margin=4.
	custom_aabb=AABB(Vector3(-1.48,-.42,-1.4),Vector3(2.96,1.,2.8))
	actor.add_child(self)

func patch(at:Vector3,right:Vector3,back:Vector3,value:float):
	if value*strength<.006 or used>=multimesh.instance_count:return
	multimesh.set_instance_transform(used,inverse*Transform3D(Basis(right,Vector3.UP,back),at))
	multimesh.set_instance_color(used,Color(1.,1.,1.,value*strength))
	used+=1

func footprint(p:Vector3,basis_:Basis,y:float,length:float,width:float,amount:float):
	var lift=maxf(.0,p.y-y)
	var darkness=amount*(1.-smoothstep(.002,.146,lift))
	var direction=basis_.z
	direction.y=0.
	if direction.length_squared()<.0001:direction=Vector3.BACK
	direction=direction.normalized()
	var across=Vector3.UP.cross(direction)
	p.y=y+.003
	patch(p,across*(width+lift*.52),direction*(length+lift*.28),darkness)
	return darkness

func soles(legs:Array,rigs:Array,beds:Array):
	used=0
	inverse=global_transform.affine_inverse()
	var size=global_basis.y.length()
	var center=global_position
	center.y=(beds[0]+beds[1])*.5+.003
	var axis=global_basis.z.slide(Vector3.UP).normalized()
	patch(center-axis*.021,Vector3.UP.cross(axis)*.333*size,axis*.368*size,.167)
	for j in 2:
		var ankle=legs[j].global_transform*rigs[j].get_bone_global_pose(2)
		var toe=legs[j].global_transform*rigs[j].get_bone_global_pose(3)
		var heel=ankle*Vector3(.0,-.080,.031)
		var ball=toe*Vector3(.0,-.021,-.026)
		rear[j]=footprint(heel,ankle.basis,beds[j],.129*size,.094*size,.55)
		fore[j]=footprint(ball,toe.basis,beds[j],.128*size,.102*size,.57)
	multimesh.visible_instance_count=used
	visible=used>0

func contact(at:Vector3,line:Vector3,opacity:float):
	line.y=.0
	line=line.normalized()
	at.y=global_position.y+.0035
	patch(at,line*.160,Vector3.UP.cross(line)*.074,opacity)
	multimesh.visible_instance_count=used
