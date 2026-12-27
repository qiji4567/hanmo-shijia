extends RefCounted
## Advance a real worker through the end of his shift, following the
## district's road and doorstep routine. The shot begins on the last step.
var route
var d
var minimum=INF
var high=0.
var released=0
var peak=0.
var contacts=0
var previous=Vector3.INF
var name:String
func open(game,study:String):
	d=game.district
	name=study
	game.automatic=false
	route=d.households.street_evening.routines[OS.get_environment("PORTER_INDEX").to_int()]
	assert(route.load_prop!=null and route.stage=="duty")
	game.advance_time(10.31)
	game._process(.01)
	var axes=route.home.basis
	d.start_walk(route.seat+axes*Vector3(1.95,0.,2.18))
	view(0.)
	for k in 430:
		d.elapsed+=.14
		d.households.animate(d.elapsed,d.local_hour)
		if name=="chat":
			if route.stage=="porch" and route.porch_time>=10.02:break
		elif name in ["seat","dish"]:
			if route.stage=="porch" and route.porch_time>=(2.20 if name=="seat" else 2.95):break
		elif route.stage=="homeward" and route.position.distance_to(route.seat)<1.05:break
	# Sync the house after skipping the approach, just as on scene entry.
	d.hearths.present(0.,d.local_hour,d.camera.position,Vector2.ZERO)
	print("Home ",route.row[0].name," at ",route.position," to ",route.seat," stage ",route.stage," hour ",d.local_hour)
	assert(route.stage==("porch" if name in ["seat","dish","chat"] else "homeward"))
func view(u:float):
	var axes=route.home.basis
	var aim=route.seat+axes*Vector3(.22,.956-.202*u,.11)
	var off=axes*Vector3(-.84+.58*u,1.68-aim.y,2.46-.06*u)
	if name=="seat":
		aim=route.seat+axes*Vector3(.09,.911-.195*u,.123)
		off=axes*Vector3(-2.12-.06*u,1.68-aim.y,.85+.21*u)
	if name=="dish":
		aim=route.seat+axes*Vector3(-.01,.992-.161*u,.144)
		off=axes*Vector3(-1.53+.11*u,1.68-aim.y,.41+.21*u)
	if name=="chat":
		aim=route.seat+axes*Vector3(.66+.25*u,.935,.038)
		off=axes*Vector3(-.38+.61*u,1.68-aim.y,2.46+.28*u)
	d.walker.position=aim+off-Vector3.UP*1.68
	d.heading=atan2(off.x,off.z)
	d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
	d.camera.fov=34. if name=="chat" else 46.
	d.refresh_camera()
func frame(tick:int):
	view(smoothstep(.06,.91,tick/144.))
	var actor=route.visual.model
	var prop=route.load_prop
	var at=prop.to_global(actor.POLE_REST)
	var hand=actor.global_transform*(actor.rig.get_bone_global_pose(actor.limbs[1]+3)*actor.POLE_CENTER)
	var local=prop.to_local(hand)-actor.POLE_REST
	var gap=Vector2(local.x,local.y).length()
	if actor.activity=="carry" and route.porch_time<2.5:
		peak=maxf(peak,gap)
		contacts+=1
	if route.stage=="porch" and route.porch_time>2.59:
		if previous.is_finite():high=maxf(high,previous.distance_to(at))
		previous=at
		if gap>.15:released+=1
		for hook in route.baskets.hooks:
			var floor_point=hook.to_global(Vector3.DOWN*.622)
			minimum=minf(minimum,floor_point.y-d.land.height_at(floor_point.x,floor_point.z))
	if tick==142:
		print("Contact ",contacts," grip ",peak," settled ",high," floor ",minimum," released ",released," supper ",route.eating)
		assert((actor.partner.is_finite() if name=="chat" else route.eating) and route.baskets.is_visible_in_tree() and d.on_foot and d.camera.current)
	return tick>=143
