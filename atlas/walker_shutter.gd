extends RefCounted
## Player operation of an unattended room. Approach through normal character
## motion. Never move a resident, warp the player or rotate the building.
const Motion=preload("res://atlas/guest_ventilation.gd")
var active:=false
var arrived:=false
var working:=false
var held:=false
var clock:=.0
var yaw:=.0
var linger:=.0
var stalled:=.0
var aim:=.0
var grip_error:=.0
var hands=[Vector3.ZERO,Vector3.ZERO]
var record:Dictionary
var motion=Motion.new()
var station:=Vector3.ZERO

func option(window,p:Vector3)->String:
	if active or window.staffed or window.occupied or not window.beside(p):return ""
	return "关窗" if window.fractions.x+window.fractions.y>1. else "开窗"

func begin(d,window)->bool:
	var action=option(window,d.walker.position)
	if action.is_empty():return false
	var local=window.to_local(d.walker.position)
	station=window.to_global(Vector3(0.,local.y,window.STANCE))
	var z=window.global_basis.z
	yaw=atan2(z.x,z.z)
	aim=.0 if action=="关窗" else 1.
	record={"shutter":window,"phase":.17}
	window.occupied=true
	active=true
	arrived=false
	working=false
	held=false
	stalled=.0
	clock=.0
	linger=.0
	grip_error=.0
	d.walker.velocity=Vector3.ZERO
	d.walker_body.shutter=self
	d.context_timer=.0
	d.shutter_button.hide()
	d.refresh_camera()
	return true

func stop(d):
	if not active:return
	active=false
	if is_instance_valid(record.shutter):
		record.shutter.occupied=false
		if working and record.shutter.fractions.is_equal_approx(Vector2.ONE*aim):
			record.shutter.shelter_requested=aim==.0
			record.shutter.target=aim
	working=false
	held=false
	arrived=false
	motion.stop()
	d.walker.velocity=Vector3.ZERO
	var body=d.walker_body
	body.shutter=null
	body.gait.work_shift=Vector3.ZERO
	body.gait.work_bend=Vector3.ZERO
	body.gait.work_stance=Vector2.ZERO
	body.gait.neck.show()
	body.walker_head.show()
	body.visible=d.on_foot and d.third_person
	d.context_timer=.0
	record={}

func step(d,dt:float):
	if not active:return
	if not d.on_foot or not is_instance_valid(record.shutter) or record.shutter.staffed or d.view_inspection_height<d.EYE_HEIGHT:
		stop(d)
		return
	var diff=station-d.walker.position
	diff.y=.0
	var gap=diff.length()
	if gap>2.61 or (arrived and gap>.065) or stalled>.49:
		stop(d)
		return
	# The first person camera follows the hands. The third person camera
	# remains free to orbit, independent from the body's facing direction.
	if not d.third_person:
		d.heading=rotate_toward(d.heading,yaw,dt*4.1)
		d.elevation=move_toward(d.elevation,-.23-.33*motion.attention,dt*1.56)
	if not arrived and gap>.007:
		var speed=minf(1.34,minf(gap/maxf(dt,.001),.27+gap*5.9))
		d.move_walker(diff.normalized()*(speed/d.WALK_SPEED),dt,false)
		var remaining=station-d.walker.position
		stalled=stalled+dt if Vector2(remaining.x,remaining.z).length()>=gap-.0001 else .0
	else:
		d.walker.velocity=Vector3.ZERO
		arrived=true
		if absf(angle_difference(d.walker_body.rotation.y,yaw))<.012 and d.walker_body.gait.strength<.04:
			linger+=dt
			if linger>.06:working=true
	if working and clock>.0 and not motion.active:
		stop(d)
	d.refresh_camera()

func prepare(body,dt:float):
	clock+=dt*1.25
	motion.prepare(body.figure,record,body.gait,clock,null,aim)
	# The walk ends in its own planted stance. Do not slide the soles out
	# to match the broader stance used by the resident.
	body.gait.work_stance=Vector2.ZERO
	var blend=smoothstep(.0,.24,motion.time)*(1.-smoothstep(4.62,4.93,motion.time))
	body.gait.work_shift*=blend
	body.gait.work_bend*=blend

func pose(body):
	var t=motion.time
	var blend=smoothstep(.0,.33,t)*(1.-smoothstep(4.59,4.93,t))
	var idle=[]
	if blend<.999:
		for arm in body.arms:
			idle.append([arm.transform,arm.get_meta("elbow").transform,arm.get_meta("wrist").transform])
	var head=body.walker_head.quaternion
	grip_error=motion.pose(body.row,record,body.gait,clock,hands)
	held=motion.held
	if blend<.999:
		for j in 2:
			var arm=body.arms[j]
			var links=[arm,arm.get_meta("elbow"),arm.get_meta("wrist")]
			for i in links.size():
				links[i].transform=idle[j][i].interpolate_with(links[i].transform,blend)
		body.walker_head.quaternion=head.slerp(body.walker_head.quaternion,blend)
