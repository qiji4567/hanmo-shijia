extends Node3D
## Articulated visual only. World simulation owns locomotion and inventory.
const PACK=preload("people.glb")
const FABRIC=preload("human.gdshader")
const TEXTURES={
	"eyebrow001":[8,"eyebrow001.png"],"eyebrow003":[8,"eyebrow003.png"],
	"eyelashes01":[8,"eyelashes01.png"],"ponytail01":[9,"ponytail01_diffuse.png"],"short04":[9,"short04_diffuse.png"],
	"Man":[1,"young_asian_male.png"],"Woman":[1,"young_asian_female.png"],
	"Elder":[1,"old_asian_male.png"],"Eyes":[2,"brown_eye.png"],
	"wood":[3,""],"Hair":[3,""],"Metal":[6,""],"Palm":[0,""],
	"Linen":[4,"rough_linen_Diffuse.jpg"],"Silk":[5,"quatrefoil_jacquard_fabric_Diffuse.jpg"]}
static var meshes:Dictionary={}
static var surfaces:Dictionary={}
static var palettes:Dictionary={}
const DYES=[Vector3(1.,1.,1.),Vector3(1.22,.91,.73),Vector3(.81,.92,1.24),Vector3(.81,1.14,.96),Vector3(1.18,.85,.97),Vector3(1.32,1.22,1.18)]
func wardrobe(variant:int):
	var shade=posmod(variant, DYES.size())
	var code=shade+int(market)*DYES.size()
	if not palettes.has(code):
		var colors=surfaces[market].duplicate()
		for key in ["Linen","Silk"]:
			colors[key]=colors[key].duplicate()
			colors[key].set_shader_parameter("dye",DYES[shade])
		palettes[code]=colors
	return palettes[code]

var face:MeshInstance3D
var face_layers: Array[ShaderMaterial]=[]
var skin_layer:ShaderMaterial
var face_age:=-1
var expression:=Vector4.ZERO
var eye_target:=Vector2.ZERO
var brow:=0.

func age_face(years:int):
	if years==face_age:return
	face_age=years
	var maturity=smoothstep(31.,73.,years)
	for i in face.mesh.get_surface_count():
		var layer=face.get_surface_override_material(i)
		if layer.get_shader_parameter("mode") in [1,3,8,9]:
			layer.set_shader_parameter("maturity",maturity)

func fit_face():
	for i in face.mesh.get_surface_count():
		var layer=face.get_surface_override_material(i)
		var mode=layer.get_shader_parameter("mode")
		if dress==0 and mode==4:
			var straw=layer.duplicate()
			straw.set_shader_parameter("mode",10)
			face.set_surface_override_material(i,straw)
			continue
		if mode not in [1,2,3,8,9]:continue
		var unique=layer.duplicate()
		face.set_surface_override_material(i,unique)
		if mode in [1,2,8]:face_layers.append(unique)
		if mode==1:skin_layer=unique
	age_face(59 if dress==2 else 26)

func animate_face(t:float):
	var eyes=get_viewport().get_camera_3d() if is_inside_tree() else null
	if eyes!=null and eyes.global_position.distance_squared_to(global_position)>10.*10.:return
	var source=rig.get_bone_global_pose(rig.HEAD)
	var chest=rig.get_bone_global_pose(rig.CHEST)
	var bind=rig.rest_points[rig.HEAD]-rig.rest_points[rig.CHEST]
	var collar=source.affine_inverse()*chest*Transform3D(Basis.IDENTITY,bind)
	skin_layer.set_shader_parameter("collar",collar)
	skin_layer.set_shader_parameter("jaw",jaw)
	# Seed blinks by identity, independent of travel across the map.
	var beat=fposmod(t+identifier*1.387,8.29)
	var since=minf(absf(beat-2.13),absf(beat-5.48))
	var blink=1.-smoothstep(.019,.104,since)
	var dart=floorf((t+identifier)*1.33)
	var glance=.00082*sin(dart*16.32)
	expression=Vector4(clampf(eye_target.x+glance,-.004,.004),eye_target.y,blink,brow)
	for layer in face_layers:layer.set_shader_parameter("expression",expression)

var skirt:MeshInstance3D
var folds:ShaderMaterial
var limbs:=[]
var phase:=0.
var identifier:=0.
var market:=false
var dress:=0
var last_ground:=Vector3.INF

static func prepare():
	if not meshes.is_empty(): return
	var library=PACK.instantiate()
	for part in library.get_children(): meshes[part.name]=part.mesh
	library.free()
	for lit in [true,false]:
		surfaces[lit]={}
		for key in TEXTURES:
			var mat=ShaderMaterial.new()
			mat.shader=FABRIC
			mat.set_shader_parameter("mode",TEXTURES[key][0])
			if TEXTURES[key][1]!="": mat.set_shader_parameter("tex",load("res://luoyang/"+TEXTURES[key][1]))
			mat.set_shader_parameter("lanterns",lit)
			surfaces[lit][key]=mat

func part(key:String,ancestor:Node3D,p:Vector3=Vector3.ZERO):
	var model:=MeshInstance3D.new()
	model.mesh=meshes[key]
	for i in model.mesh.get_surface_count():
		var name_key=model.mesh.surface_get_material(i).resource_name
		model.set_surface_override_material(i,surfaces[market][name_key])
	model.position=p
	ancestor.add_child(model)
	model.visibility_range_end=46.
	return model

var rig:=preload("rig.gd").new()
var clock:=-1.
var motion:=0.
var sleeves:=[preload("sleeve.gd").new(),preload("sleeve.gd").new()]
var fabric:=preload("cloth.gd").new()
var head_mount:=BoneAttachment3D.new()
var energy:=0.
var activity:=""
var encounter:=0.
var attention:=0.
var trade_beat:=0.
var trade_rest:=Vector3.INF
var page_angle:=.41
var tray_tilt:=0.
var blade_clearance:=0.
var pick_time:=0.
const SICKLE_CENTER=Vector3(.034,-.091,0.)
var pick_axis:=Vector3.FORWARD
var pick_target:=Vector3.ZERO
var carry_adjust:=0.
var last_carry:=-1.
var carry_gap:=INF
var sickle_axis:=Vector3(-.46,-.64,.60)
var gather_grip:=0.
var tool_axis:=Vector3.FORWARD
var action_time:=0.
var last_action:=""
var kneel:=0.
var serve_time:=0.
var dish_spot:=Vector3.ZERO
var sip:=0.
var jaw:=0.
var lean:=0.
var gaze:=Vector2.ZERO
var wrist_targets:=[Vector3.ZERO,Vector3.ZERO]
var hold:=Vector2.ZERO
var shoulder_drive:=[Vector2.ZERO,Vector2.ZERO]
var facing_lag:=0.
var last_yaw:=INF
var pivot_arc:=PI
var pivot:=0. # Signed progress through a scheduled about-turn.


# Targets are in bind space, relative to the pelvis. Weight changes are
# continuous across shift changes so that arms ease out of their work pose.
func gesture(dt:float):
	if activity!=last_action:
		action_time=0.
		last_action=activity
	action_time+=dt
	sip=0.
	var mouth=0.
	var u=fposmod(action_time+identifier*.51,5.8)
	trade_beat=u
	var reach_out=smoothstep(.55,1.49,u)*(1.-smoothstep(3.75,4.68,u))
	var present=smoothstep(1.52,2.13,u)*(1.-smoothstep(3.,3.77,u))
	var lean_to=0.
	var look_at_work=Vector2.ZERO
	var wanted=Vector2.ZERO
	var targets=[Vector3.ZERO,Vector3.ZERO]
	match activity:
		"sift":
			var beat=fposmod(action_time,6.4)
			var work=smoothstep(.28,1.05,beat)*(1.-smoothstep(3.32,4.29,beat))
			var check=smoothstep(3.67,4.51,beat)*(1.-smoothstep(5.32,6.27,beat))
			var angle=beat*7.8+.28*sin(2.1*beat)
			var swing=work*sin(angle)
			var raise_tray=work*cos(angle-.44)
			var center=Vector3(.063*swing,1.063+.039*raise_tray+.135*check,.411+.048*work*cos(angle)-.059*check)
			var across=Vector3(.207,.016*work*cos(angle+.45),.012*swing)
			targets[0]=center-across
			targets[1]=center+across
			wanted=Vector2.ONE
			tray_tilt=-.063+.094*raise_tray-.18*check
			lean_to=.105+.052*work*sin(angle-.9)+.082*check
			look_at_work=Vector2(.38+.063*check+.02*raise_tray,.14*swing)
		"show_goods":
			# First look at the counter, then raise the piece and turn it
			# toward the passing customer before lowering it back.
			var extend=smoothstep(.35,1.19,u)*(1.-smoothstep(4.25,5.12,u))
			var lift=smoothstep(1.77,2.47,u)*(1.-smoothstep(3.14,3.87,u))
			var offer=smoothstep(2.25,2.94,u)*(1.-smoothstep(3.,3.57,u))
			var toward=trade_rest.lerp(Vector3(.056,1.265,.345+.183*offer),lift)
			wanted=Vector2(.76*extend,extend)
			lean_to=extend*(.486-.395*lift)
			look_at_work=Vector2(.185*extend-.213*lift,.145*extend-.26*offer)
			targets[1]=toward
			targets[0]=Vector3(-.19+.167*lift,1.018+.161*lift,.494-.156*lift+.172*offer)
		"sell","buy","talk":
			lean_to=.19*reach_out-.13*present
			look_at_work=Vector2(.27*reach_out-.35*present,.29*sin(u*1.17))
			wanted=Vector2(.84*reach_out,reach_out)
			targets[0]=Vector3(-.17,1.03+.14*present,.46-.17*present)
			targets[1]=Vector3(.16-.17*present,1.07+.34*present,.58-.245*present)
			if activity=="talk":
				targets[0].y+=.1
				targets[1].z-=.12
		"lift_hoe":
			wanted.x=1.
			targets[0]=Vector3(-.327,.848,.116)
			var reach=smoothstep(0.,.32,pick_time)
			var lift=smoothstep(.43,.94,pick_time)
			lean_to=.082+.182*reach*(1.-lift)
			look_at_work=Vector2(.32,-.38)*reach*(1.-lift)
		"carry_hoe":
			wanted.x=1.
			var swing=sin(phase-.54)
			targets[0]=Vector3(-.327+.018*swing,.835+.024*cos(phase*2.),.107+.053*swing)
			lean_to=.055
			look_at_work=Vector2(.235 if uneven_ground else .032,.052*sin(action_time*1.09))
		"carry":
			wanted.y=1.
			targets[1]=Vector3(.173,1.38+.018*sin(u),.31)
			lean_to=.051
			look_at_work=Vector2(.045,.065*sin(u))
		"read":
			var beat=fposmod(action_time,6.32)
			var lift=smoothstep(.24,1.06,beat)*(1.-smoothstep(3.51,4.19,beat))
			var scan=smoothstep(1.06,3.64,beat)
			var settle=smoothstep(3.99,4.53,beat)*(1.-smoothstep(4.6,5.31,beat))
			var bias=.018*sin(beat*1.9)*lift
			var center=Vector3(.025*settle,1.024+.207*lift,.33+.067*lift+.011*sin(beat*2.4))
			var across=Vector3(.104,.01+bias,.006-.024*settle)
			wanted=Vector2.ONE
			targets[0]=center-across
			targets[1]=center+across
			page_angle=.66-.31*lift+.078*sin(2.7*beat)
			look_at_work=Vector2(.031+.341*lift+.028*lift*sin(beat*7.),(-.161+.322*scan)*lift+.24*settle)
			lean_to=.027+.082*lift
		"weave","pack":
			wanted=Vector2.ONE
			var wave=sin(action_time*3.5+identifier)
			lean_to=.095+.04*wave
			look_at_work=Vector2(.245,.13*wave)
			targets[0]=Vector3(-.104,1.12,.36)+Vector3(.108,.032,.073)*wave
			targets[1]=Vector3(.083,1.18,.34)-Vector3(.108,.039,.082)*wave
		"hoe":
			# The trailing hand raises the haft. Strike, draw the blade back
			# through the soil, then lift and reach for the next patch.
			var beat=fposmod(action_time+.13*identifier,2.46)
			var strike=smoothstep(.34,.86,beat)
			var draw=smoothstep(.86,1.56,beat)
			var reset=smoothstep(1.51,2.36,beat)
			var raised=1.-strike+reset
			blade_clearance=.009+.418*raised
			var angle=.943-.345*raised+.071*draw*(1.-reset)
			tool_axis=Vector3(-.195,-sin(angle),cos(angle)).normalized()
			var reach_z=.815-.217*draw*(1.-reset)+.11*raised
			var edge=Vector3(-.115,blade_clearance,reach_z)
			var up=Vector3.RIGHT.rotated(Vector3.UP,atan2(tool_axis.x,tool_axis.z)).cross(tool_axis).normalized()
			var rear=edge-tool_axis*1.067-up*.17
			targets[1]=rear
			targets[0]=rear+tool_axis*.245
			wanted=Vector2.ONE
			lean_to=.166+.453*(1.-raised)+.038*sin(beat*4.3)
			look_at_work=Vector2(.205+.11*raised,-.128)
		"lift_sickle":
			wanted.x=1.
			targets[0]=Vector3(-.354,.846,.14)
			var effort=smoothstep(.0,.17,pick_time)*(1.-smoothstep(.28,.8,pick_time))
			lean_to=.083+.271*effort
			look_at_work=Vector2(.39,-.39)*effort
			sickle_axis=pick_axis.slerp(Vector3(-.46,-.64,.60).normalized(),smoothstep(.27,.88,pick_time))
		"carry_sickle":
			wanted.x=1.
			targets[0]=Vector3(-.354,.846+.018*cos(phase*2.),.14+.055*sin(phase-.45))
			sickle_axis=sickle_axis.lerp(Vector3(-.46,-.64,.60),1.-exp(-dt*10.))
			lean_to=.049
			look_at_work=Vector2(.14,.063*sin(action_time))
		"reap":
			# Brace the stems above the blade, draw the hook across the
			# stalks, then lift the free hand before resetting the wrist.
			var beat=fposmod(action_time*(1.+.046*sin(identifier)),2.57)
			var gather=smoothstep(.08,.73,beat)
			var dip=smoothstep(.32,.99,beat)
			var cut=smoothstep(1.02,1.53,beat)
			var lift=smoothstep(1.47,2.29,beat)
			var reset=smoothstep(1.75,2.48,beat)
			var low=dip*(1.-lift)
			var pull=cut*(1.-reset)
			gather_grip=gather*(1.-smoothstep(1.85,2.28,beat))
			wanted=Vector2.ONE
			targets[0]=Vector3(-.32+.219*low-.332*pull,.899-.271*low,.203+.409*low-.139*pull)
			targets[1]=Vector3(.242-.199*gather_grip+.11*pull,1.009-.134*gather_grip+.23*pull,.246+.402*gather_grip-.11*pull)
			lean_to=.153+.64*low+.152*gather_grip
			look_at_work=Vector2(.26-.127*low,.093-.298*pull)
			var axis=Vector3(-.46+.689*low-.351*pull,-.64-.117*low,.60+.09*low)
			sickle_axis=sickle_axis.lerp(axis,1.-exp(-dt*12.))
		"farm":
			var lift=.5-.5*cos(action_time*2.6+identifier)
			wanted=Vector2.ONE
			lean_to=.36-.28*lift
			look_at_work=Vector2(.34-.29*lift,.09*sin(action_time*1.3))
			targets[0]=Vector3(-.09,.76+.56*lift,.41+.08*lift)
			targets[1]=Vector3(.08,.93+.49*lift,.21+.11*lift)
		"eat","drink":
			wanted=Vector2.ONE
			var beat=fposmod(action_time*(1.+.058*sin(identifier)),5.3)
			sip=smoothstep(1.04,2.04,beat)*(1.-smoothstep(2.83,3.79,beat))
			sip*=1.-smoothstep(8.17,9.,serve_time)
			lean_to=.093+.067*sip
			targets[1]=Vector3(.078,1.087+.326*sip,.385-.086*sip)
			targets[0]=targets[1]+Vector3(-.156,-.006,.005)
			var pause=smoothstep(3.37,4.06,beat)*(1.-smoothstep(4.6,5.28,beat))
			var chew=smoothstep(2.77,3.19,beat)*(1.-smoothstep(4.65,5.08,beat))
			var rhythm=(beat-3.)*11.1+.36*sin(beat*6.2)+identifier
			if activity=="eat":mouth=chew*(.52+.48*cos(rhythm))
			var swallow=smoothstep(2.37,2.76,beat)*(1.-smoothstep(2.76,3.28,beat))
			look_at_work=Vector2(.226-.171*sip-.27*pause-.085*swallow+.018*mouth,.036*cos(beat)+.29*pause)
			lean_to-=.081*pause
			var set_down=smoothstep(8.78,9.95,serve_time)
			var withdraw=smoothstep(10.36,11.,serve_time)
			lean_to=lerpf(lean_to,.41,set_down)*(1.-withdraw*.84)
			look_at_work=look_at_work.lerp(Vector2(.24,.0),set_down)
			wanted*=1.-smoothstep(10.61,11.,serve_time)
		"light":
			wanted.y=.94
			targets[1]=Vector3(.35,1.05,.41)
		"greet","nod":
			var focus=smoothstep(0.,.32,encounter)*(1.-smoothstep(1.57,2.19,encounter))
			look_at_work.y=attention*focus
			if activity=="greet":
				var lift=smoothstep(.18,.69,encounter)*(1.-smoothstep(1.17,1.76,encounter))
				wanted.x=lift
				targets[0]=Vector3(-.34+.069*sin(8.4*encounter),1.46+.09*lift,.32)
			else:
				var dip=smoothstep(.48,.88,encounter)*(1.-smoothstep(.91,1.41,encounter))
				look_at_work.x=.205*dip
				lean_to=.083*dip
		"wave":
			wanted.x=reach_out
			targets[0]=Vector3(-.365+.085*sin(6.*u),1.555,.32)
			look_at_work.y=-.3*reach_out
	var weight=1.-exp(-dt*8.)
	jaw=lerpf(jaw,mouth,1.-exp(-dt*29.))
	lean=lerpf(lean,lean_to,weight)
	gaze=gaze.lerp(look_at_work,weight)
	var focus=Vector2(look_at_work.y*.005,-look_at_work.x*.010)
	if activity=="sift":focus.y+=.0033*smoothstep(3.67,4.51,fposmod(action_time,6.4))*(1.-smoothstep(5.32,6.27,fposmod(action_time,6.4)))
	eye_target=eye_target.lerp(focus.clamp(Vector2(-.004,-.0043),Vector2(.004,.0032)),1.-exp(-dt*21.))
	var intent=1. if activity in ["greet","nod","talk"] else clampf(-2.7*gaze.x,-1.,.6)
	brow=lerpf(brow,intent,weight)
	hold=hold.lerp(wanted,weight)
	for j in 2:
		if targets[j]!=Vector3.ZERO:
			wrist_targets[j]=targets[j] if hold[j]<.04 or wrist_targets[j]==Vector3.ZERO else wrist_targets[j].lerp(targets[j],weight)

# Lower lip depth sampled on the five head meshes at y=.044, x=0.
func lip_local()->Vector3:
	var depth:float=[.1195,.1149,.1119,.1195,.1149][dress]
	return rig.get_bone_global_pose(rig.HEAD)*(face.transform*Vector3(0.,.044,depth))

func bowl_axes()->Basis:
	var tip=(.39 if activity=="drink" else .29)*smoothstep(.52,1.,sip)
	return Basis(Vector3.RIGHT,-tip)

# Two-link reach with outward elbow pole. The forearm includes the palm.
func reach_hand(j:int,b:int,base:float):
	if hold[j]<.003:return
	var shoulder=rig.get_bone_global_pose(b+1).origin
	var target:Vector3=wrist_targets[j]+Vector3.UP*(base-.901)
	if sip>.53 and activity in ["eat","drink"]:
		# Work backwards from the near rim, including the foot-to-grip offset.
		# Solve both arms before attaching the bowl to their actual palms.
		var contact=lip_local()-bowl_axes()*Vector3(0.,.064,-.093)
		target=target.lerp(contact+Vector3((2*j-1)*.078,0.,0.),smoothstep(.53,.995,sip))
	if serve_time>8.95 and activity=="eat":
		var settle=smoothstep(8.95,10.18,serve_time)
		var retract=smoothstep(10.33,10.83,serve_time)
		var grip=dish_spot+Vector3((2*j-1)*(.078+.074*retract),-.031+.095*retract,-.122*retract)
		target=target.lerp(grip,settle)
	if activity=="lift_sickle" and j==0:
		var approach=smoothstep(.0,.17,pick_time)
		hold.x=maxf(hold.x,approach)
		target=target.lerp(pick_target,approach*(1.-smoothstep(.26,.79,pick_time)))
	if activity=="lift_hoe" and j==0:
		var approach=smoothstep(.02,.315,pick_time)
		var lift=smoothstep(.43,.89,pick_time)
		hold.x=maxf(hold.x,approach)
		target=target.lerp(pick_target,approach*(1.-lift))
	var hook=j==0 and activity in ["reap","carry_sickle","lift_sickle"]
	var cupping=activity in ["eat","drink","show_goods","sift"]
	var hand_axis=Quaternion.from_euler(Vector3(0.,(2*j-1)*1.09,-(2*j-1)*1.39))
	if hook:
		# The timber crosses the finger row. Solve for the wrist behind
		# that cylinder, leaving the wooden shaft outside the palm mesh.
		hand_axis=Basis.looking_at(-sickle_axis.normalized(),Vector3.UP).get_rotation_quaternion()
		target-=hand_axis*SICKLE_CENTER
	elif cupping:target-=hand_axis*Vector3.DOWN*.06
	var fore_length=.263 if cupping or hook else .323
	var delta=target-shoulder
	var distance=clampf(delta.length(),.115,.303+fore_length-.0005)
	var axis=delta.normalized()
	var pole=Vector3((j*2-1)*.57,-1.,-.52)
	pole=(pole-axis*axis.dot(pole)).normalized()
	var along=(.303*.303-fore_length*fore_length+distance*distance)/(2.*distance)
	var elbow=axis*along+pole*sqrt(maxf(0.,.303*.303-along*along))
	var fore=axis*distance-elbow
	var parent=rig.get_bone_global_pose(b).basis
	var q=Quaternion(Vector3.DOWN,parent.inverse()*elbow.normalized())
	var e=Quaternion(Vector3.DOWN,q.inverse()*(parent.inverse()*fore.normalized()))
	rig.set_bone_pose_rotation(b+1,rig.get_bone_pose_rotation(b+1).slerp(q,hold[j]))
	rig.set_bone_pose_rotation(b+2,rig.get_bone_pose_rotation(b+2).slerp(e,hold[j]))
	var grip_axis=(parent.get_rotation_quaternion()*q*e).inverse()*hand_axis if cupping or hook else Quaternion.IDENTITY
	rig.set_bone_pose_rotation(b+3,rig.get_bone_pose_rotation(b+3).slerp(grip_axis,hold[j]))

# The road and village props have different mesh origins. Align their
# wooden axis with the palms and slide the haft a short way during impact.
func grip_hoe(tool:Node3D,edge:Vector3):
	var rear=palm(1)
	var direction=rear.direction_to(palm(0))
	var fallback=global_basis.orthonormalized()*tool_axis
	var grip=clampf(minf(hold.x,hold.y),0.,1.)
	var axis=fallback.lerp(direction,smoothstep(.61,.97,grip)).normalized()
	if absf(axis.y)>.993 or axis.length_squared()<.9:axis=fallback
	var basis=Basis.looking_at(axis,Vector3.UP).scaled_local(Vector3(1.,1.,1.19 if edge.z>-.95 else 1.08))
	var ground=global_position.y
	var tip=rear+axis*1.067-basis.y*.17
	if ground_height.is_valid():ground=ground_height.call(tip.x,tip.z)
	var correction=clampf((ground+blade_clearance-tip.y)/minf(-.32,axis.y),-.19,.18)
	tip+=axis*correction
	tool.global_transform=Transform3D(basis,tip-basis*edge)

# Both hoe meshes run along -Z. Rotate about the actual grip, never
# translate the haft off the fingers to clear a bank. Measure the blade
# corners and front edge instead of treating the blade as a point.
func carry_hoe(tool:Node3D,country:=false):
	var hand=palm(0)
	var grip=Vector3(0.,-.49,-.34) if country else Vector3(0.,0.,-.20)
	var frame=global_basis.orthonormalized()
	var down=.538+.073*sin(phase-.89)+.026*sin(action_time*2.)
	var result=Transform3D.IDENTITY
	var dt=clock-last_carry
	carry_adjust=carry_adjust*exp(-dt*6.) if dt>=0. and dt<.25 else 0.
	last_carry=clock
	var lead=frame.z*.138
	var ground=global_position.y
	for pass_index in 5:
		var pitch=down-carry_adjust
		var axis=frame*Vector3(-.106,-sin(pitch),cos(pitch)).normalized()
		var axes=Basis.looking_at(axis,Vector3.UP)
		result=Transform3D(axes,hand-axes*grip)
		carry_gap=INF
		for side in [-1.,0.,1.]:
			for depth in [-1.,1.]:
				var edge=Vector3(side*.062,-.682,-1.07+depth*.063) if country else Vector3(side*.095,-.182,-.87+depth*.024)
				var point=result*edge
				if ground_height.is_valid():
					ground=ground_height.call(point.x,point.z)
					if uneven_ground:
						ground=maxf(ground,ground_height.call(point.x+lead.x,point.z+lead.z)-.03)
				carry_gap=minf(carry_gap,point.y-ground)
		if carry_gap>=.15:break
		if pass_index<4:carry_adjust+=clampf((.16-carry_gap)*1.9,.016,.32)
	tool.global_transform=result

func sickle_grip()->Vector3:
	return global_transform*(rig.get_bone_global_pose(limbs[0]+3)*SICKLE_CENTER)

func palm(j:int)->Vector3:
	return global_transform*(rig.get_bone_global_pose(limbs[j]+3)*Vector3(0,-.06,0))


func build(style:int,variant:int,lit:bool):
	prepare()
	market=lit
	identifier=float(posmod(variant,151))*.73
	dress=style
	phase=identifier
	var suffix=str(style)
	add_child(rig)
	rig.fit(style in [1,4])
	rig.add_child(head_mount)
	head_mount.bone_idx=rig.HEAD
	face=part("Head"+suffix,head_mount)
	face.scale=Vector3(.987+.046*sin(identifier),.995+.031*cos(identifier),1.)
	fit_face()
	var colors=wardrobe(variant)
	rig.wear(meshes["Tunic"+suffix],"Tunic"+suffix,colors,0)
	skirt=part("Hem"+suffix,self)
	folds=skirt.get_surface_override_material(0).duplicate()
	folds.set_shader_parameter("mode",7)
	folds.set_shader_parameter("dye",DYES[posmod(variant,DYES.size())])
	fabric.setup(style,folds)
	for i in skirt.mesh.get_surface_count(): skirt.set_surface_override_material(i,folds)
	for side in [-1,1]:
		var start=rig.FIRST+limbs.size()*rig.STEP
		limbs.append(start)
		for key in ["Upper"+suffix,"Cuff"+suffix,"Hand","Leg"+suffix,"Shin"+suffix,"Shoe"]:
			var piece=rig.wear(meshes[key],key,colors,start,side)
			if key.begins_with("Cuff"):sleeves[limbs.size()-1].fit(piece)
	var breadth=.955+.064*cos(identifier)
	scale=Vector3(breadth,(.947 if style in [1,4] else .992)+.026*sin(identifier),breadth)
	pose(0.,0.,0.,0.)

# Lock a supporting foot in world space. Release near toe-off and when
# a character is repositioned by the schedule, a sharp turn or a save.
var plants:=[Vector3.INF,Vector3.INF]
var support:=[false,false]
var last_step:=[0.,0.]

# Approximate the support plane over a single stride. Sampling relative
# heights also works on the raised road deck and on scaled residents.
var ground_height:=Callable()
var uneven_ground:=false
var grade:=Vector2.ZERO
var foot_roll:=[Quaternion.IDENTITY,Quaternion.IDENTITY]
var probe_peak:=0.

func sole_height(at:Vector3)->float:
	var point=to_global(at)
	return (ground_height.call(point.x,point.z)-global_position.y)/maxf(.1,global_basis.y.length())

func fit_sole(j:int,aim:Vector3,pitch:float,yaw:float,flight:float)->Vector3:
	var center=Vector3(aim.x,0.,aim.z)
	var across=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	var along=Vector3.BACK.rotated(Vector3.UP,yaw)
	var forward=(sole_height(center+along*.165)-sole_height(center-along*.06))/.225
	var lateral=(sole_height(center+across*.047)-sole_height(center-across*.047))/.094
	var tilt=(along*forward+across*lateral).limit_length(.61)
	var normal=(Vector3.UP-tilt).normalized()
	var orientation=Quaternion(Vector3.UP,normal)*Quaternion.from_euler(Vector3(pitch,yaw,0.))
	foot_roll[j]=orientation
	# Contact is with the highest point under the rolling sole, not the
	# terrain directly under the ankle. Clear the lip during swing.
	var support_y=-INF
	for z in [-.071,.05,.181]:
		for x in [-.043,.043]:
			var sole=orientation*Vector3(x,-.08,z)
			support_y=maxf(support_y,sole_height(center+sole)-sole.y)
	var rise=absf(sole_height(center+along*.26)-sole_height(center-along*.13))
	var extra=minf(.115,rise*.65)*flight
	probe_peak=maxf(probe_peak,extra)
	aim.y=support_y+maxf(0.,aim.y-.08-.18*maxf(pitch,0.)-.07*maxf(-pitch,0.))+extra
	return aim

var ground_rotation:=Quaternion.IDENTITY
var grade_origin:=Vector3.INF
var grade_forward:=Vector3.ZERO

func sample_ground(bend:float):
	if not ground_height.is_valid() or not is_inside_tree() or bend>.01:
		grade=Vector2.ZERO
		ground_rotation=Quaternion.IDENTITY
		grade_origin=Vector3.INF
		return
	var center=global_position
	var axes=global_basis
	var eye=get_viewport().get_camera_3d()
	if eye!=null and eye.global_position.distance_squared_to(center)>14.*14.:
		grade_origin=Vector3.INF
		grade=Vector2.ZERO
		ground_rotation=Quaternion.IDENTITY
		return
	if grade_origin.distance_squared_to(center)<.11*.11 and grade_forward.distance_squared_to(axes.z)<.006:return
	grade_origin=center
	grade_forward=axes.z
	for j in 2:
		var v=(axes.x if j==0 else axes.z)*.31
		var rise:float=ground_height.call(center.x+v.x,center.z+v.z)-ground_height.call(center.x-v.x,center.z-v.z)
		grade[j]=clampf(rise/(.62*maxf(.1,axes.y.length())),-.32,.32)
	ground_rotation=Quaternion(Vector3.UP,Vector3(-grade.x,1.,-grade.y).normalized())

func solve_step(j:int,b:int,a:float,amount:float,bend:float,dt:float):
	var side=j*2-1
	var u=fposmod(a,TAU)/PI
	var swing=clampf(u-1.,0.,1.)
	var flight=sin(swing*PI)
	var advance=1.-2.*u if u<1. else -cos(PI*swing)
	# The toe rolls off the ground before the heel rises. The ankle
	# dorsiflexes ahead of contact to make room for the sole.
	var toe=smoothstep(.75,1.,u)*(1.-smoothstep(1.,1.46,u))
	var heel=smoothstep(1.6,1.96,u) if u>1. else 1.-smoothstep(0.,.14,u)
	var pitch=(.36*toe-.118*heel)*amount
	var aim=Vector3(side*(.084+.028*flight*amount),.08+.064*toe*amount+.009*heel*amount+.074*flight*flight*amount,advance*.263*amount+.32*bend)
	var grounded=u<1. and bend<.04 and amount>.78 and absf(facing_lag)<.26 and is_inside_tree()
	if grounded:
		var held=Vector3.INF
		if support[j] and last_step[j]<=u and dt<.14:
			held=to_local(plants[j])
		if held==Vector3.INF or Vector2(held.x-aim.x,held.z-aim.z).length()>.133:
			plants[j]=to_global(aim)
		else:
			var release=smoothstep(.79,1.,u)
			aim.x=lerpf(held.x,aim.x,release)
			aim.z=lerpf(held.z,aim.z,release)
	support[j]=grounded
	last_step[j]=u
	var shoe_yaw=side*.085
	if pivot!=0.:
		# Each foot swings twice. Between swings its orientation and radius
		# are held in the frame of the pavement, independent of hip rotation.
		var q=absf(pivot)
		var first=signf(pivot)==side
		var stage=q*4.-(0. if first else 1.)
		var lift=clampf(stage,0.,1.)
		var finish=clampf(stage-2.,0.,1.)
		var planted=(1./3. if first else 2./3.)
		var turn=lerpf(planted*smoothstep(0.,1.,lift),1.,smoothstep(0.,1.,finish))
		var airborne=sin(PI*lift)+sin(PI*finish)
		var yaw=signf(pivot)*PI*(turn-smoothstep(.08,.92,q))
		aim=Vector3(side*(.084+.037*airborne),.08+.071*airborne,0.).rotated(Vector3.UP,yaw)
		shoe_yaw+=yaw
		pitch=.115*airborne
	if uneven_ground and ground_height.is_valid() and bend<.01:
		aim=fit_sole(j,aim,pitch,shoe_yaw,flight*amount)
	else:
		aim.y+=grade.dot(Vector2(aim.x,aim.z))+.08*(sqrt(1.+grade.length_squared())-1.)
		foot_roll[j]=ground_rotation*Quaternion.from_euler(Vector3(pitch,shoe_yaw,0.))
	if kneel>0.:
		aim=aim.lerp(Vector3(side*.105,.082,-.026),kneel)
		foot_roll[j]=foot_roll[j].slerp(Quaternion(Vector3.UP,side*.53),kneel)
	var hip=rig.get_bone_global_pose(b+4).origin
	var delta=aim-hip
	var length=clampf(delta.length(),.06,.8549)
	var axis=delta.normalized()
	var pole=Vector3(.083*side,0.,1.)
	pole=(pole-axis*pole.dot(axis)).normalized()
	var along=(.43*.43-.425*.425+length*length)/(2.*length)
	var upper=axis*along+pole*sqrt(maxf(0.,.43*.43-along*along))
	var lower=axis*length-upper
	var parent=rig.get_bone_global_pose(rig.HIPS).basis.get_rotation_quaternion()
	var thigh=Quaternion(Vector3.DOWN,upper.normalized())
	var shin=Quaternion(Vector3.DOWN,lower.normalized())
	rig.set_bone_pose_rotation(b+4,parent.inverse()*thigh)
	rig.set_bone_pose_rotation(b+5,thigh.inverse()*shin)
	rig.set_bone_pose_rotation(b+6,shin.inverse()*foot_roll[j])

func pose(t:float,stride:float,amount:float,bend:float,task:=0.,reach:=Vector2.ZERO):
	# World positions and inventory are advanced by the simulation every
	# frame. A distant rig may reuse its local pose for a few frames.
	if clock>0. and t>clock and t-clock<.126 and is_inside_tree():
		var eye=get_viewport().get_camera_3d()
		if eye!=null:
			var ray=global_position+Vector3.UP*.92-eye.global_position
			var dist2=ray.length_squared()
			if dist2>16. and -eye.global_basis.z.dot(ray)<.38*sqrt(dist2):return
			if dist2>225. and t-clock<.065:return
	var dt=clampf(t-clock,0.,.15)
	if clock<0. or t-clock>.5 or t<clock:
		motion=amount
		energy=task
	clock=t
	gesture(dt)
	motion=lerpf(motion,amount,1.-exp(-dt*12.))
	energy=lerpf(energy,task,1.-exp(-dt*7.))
	amount=motion
	task=energy
	var cycle=cos(stride)*amount
	var breath=t*1.78+identifier
	var idle=sin(t*.94+identifier)*(1.-amount)
	sample_ground(bend)
	var slope_drop=absf(grade.x)*.105+absf(grade.y)*(.27*amount)
	if uneven_ground and ground_height.is_valid():
		# Sink the pelvis on the crest so the lower leg stays in reach.
		var drop=-minf(sole_height(Vector3(0,0,.27)),sole_height(Vector3(0,0,-.27)))
		slope_drop=maxf(slope_drop,minf(.184,drop+.018))
	var base=.901-.647*kneel-slope_drop*(1.-kneel)-.019*cos(stride*2.)*amount-.24*bend-.004*idle
	var sway=.026*sin(stride-.08)*amount+.014*idle
	var look=sin(t*.76+identifier)*.18+.058*sin(t*1.41+identifier)
	if pivot!=0.:
		var lead=signf(pivot)*smoothstep(0.,.2,absf(pivot))*(1.-smoothstep(.48,.95,absf(pivot)))
		look+=.64*lead
		sway-=.037*signf(pivot)*sin(absf(pivot)*TAU*2.)
		base-=.016*pow(sin(pivot*TAU*2.),2.)
	rig.set_bone_pose_position(rig.HIPS,Vector3(sway,base,0))
	rig.turn(rig.HIPS,Vector3(.015,-.078*cycle,sway*.93))
	rig.turn(rig.WAIST,Vector3(.038*amount+grade.y*.28*amount+task*.138+.026*bend+lean*.63+.19*sin(PI*kneel),.094*cycle,-sway*1.13))
	rig.turn(rig.CHEST,Vector3(.012*sin(breath)+task*.073*sin(breath)+lean*.37,.106*cycle+task*look+.23*gaze.y,-sway*.69))
	rig.turn(rig.NECK,Vector3(.015*cos(breath)+task*.11,look*.36-.05*cycle,.017*idle))
	rig.turn(rig.HEAD,Vector3(-.028*amount+.026*sin(breath*.73)+.04*bend+gaze.x,look*.64+.77*gaze.y-.068*cycle,.014*sin(t*1.27+identifier)))
	animate_face(t)
	skirt.position=Vector3(sway*.75,base-.901,0)
	skirt.rotation.y=-.081*cycle
	for j in 2:
		var s=j*2-1
		var b=limbs[j]
		var a=stride+(PI if s<0 else 0.)
		solve_step(j,b,a,amount,bend,dt)
		var work=task*(.58+.38*sin(breath+s*1.75))
		var gather=amount*(.3+.3*sin(t*.93+identifier)) if dress in [1,4] else 0.
		var grip=reach[1-j]
		var swing=cos(a-.24)*amount
		# Raise and protract the shoulder girdle before solving the elbow.
		# The hand is constrained in body space, so it can still meet a prop.
		var extend=hold[j]*smoothstep(.18,.57,wrist_targets[j].z)
		var raise_arm=hold[j]*smoothstep(.98,1.58,wrist_targets[j].y)
		var effort=Vector2(.34*extend+.10*raise_arm,.24*raise_arm-.093*extend)
		shoulder_drive[j]=shoulder_drive[j].lerp(effort,1.-exp(-dt*13.))
		var protract=shoulder_drive[j].x
		var shrug=shoulder_drive[j].y
		rig.turn(b,Vector3(.048*raise_arm,s*(.096*swing-protract),s*(.033*sin(breath)+.126*work+shrug-.034*sin(a-.34)*amount)))
		rig.turn(b+1,Vector3(.28*swing+.085-.57*work-grip*.66-gather*.14,.06*s,s*(.115+.028*sin(breath))))
		rig.turn(b+2,Vector3(-.24-.109*cos(a-.43)*amount-.81*work-.53*grip-.89*gather,0,-s*(.127+work*.28+gather*.61)))
		rig.turn(b+3,Vector3(.035*sin(breath)-.105*work,s*.37,s*(.066*sin(a-.51)*amount+.031*idle)))

		reach_hand(j,b,base)
		var close=.17+.071*sin(breath+j)
		if activity=="show_goods":close=.12+.62*smoothstep(1.44,1.84,trade_beat)*(1.-smoothstep(3.92,4.32,trade_beat))
		elif activity=="sift":close=.67
		elif activity=="read":close=.61
		elif activity=="reap":close=.93 if j==0 else .13+.68*gather_grip
		elif activity=="carry_sickle" and j==0:close=.93
		elif activity=="lift_sickle" and j==0:close=.1+.83*smoothstep(.14,.25,pick_time)
		elif activity=="lift_hoe":close=.11+.8*smoothstep(.27,.42,pick_time)
		elif activity in ["carry","carry_hoe","light","weave","farm","hoe","eat","drink"]:close=.88
		elif activity in ["greet","wave"]:close=0.
		if serve_time>10.:close*=1.-smoothstep(10.15,10.54,serve_time)
		rig.articulate(j,lerpf(.17+.042*cycle,close,hold[j]),.32+.5*hold[j]*(1.-close))
		if j==0 and activity in ["reap","carry_sickle","lift_sickle"]:
			rig.wrap_handle(hold.x*(smoothstep(.135,.245,pick_time) if activity=="lift_sickle" else 1.))
	if is_inside_tree():
		fabric.update(dt,skirt.global_transform,self,folds,bend,identifier)
		var camera=get_viewport().get_camera_3d()
		if camera==null or camera.global_position.distance_squared_to(global_position)<121.:
			for j in 2:sleeves[j].simulate(self,limbs[j]+2,dt,fabric.wind)

func follow(t:float,pos:Vector3,bend:float,arms:Vector2,walking_now:bool,task:=0.):
	# Smooth abrupt direction changes at a route end without changing pathfinding.
	var forward=get_parent().global_basis.z if is_inside_tree() else get_parent().basis.z
	var yaw=atan2(forward.x,forward.z)
	if pivot==0. and last_yaw!=INF and t>=clock and t-clock<.35:
		var remaining=wrapf(facing_lag+last_yaw-yaw,-PI,PI)
		facing_lag=remaining*exp(-7.2*(t-clock))
		# A long tool amplifies the first few degrees of a turn at route changes.
		if activity in ["carry_hoe","hoe"]:
			facing_lag=move_toward(remaining,facing_lag,3.05*(t-clock))
	else: facing_lag=0.
	rotation.y=PI+facing_lag
	last_yaw=yaw
	if last_ground!=Vector3.INF:
		var travel=Vector2(pos.x-last_ground.x,pos.z-last_ground.z).length()
		if travel<1.8:
			var body_scale=global_basis.z.length() if is_inside_tree() else scale.z
			phase+=travel*PI/(.526*maxf(.16,body_scale))
		else: support.fill(false)
	last_ground=pos
	pose(t,phase,1. if walking_now else 0.,bend,task,arms)
