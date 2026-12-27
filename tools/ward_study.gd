extends RefCounted
## Approach a registered address from the public street, using the player's
## normal ground, movement, collisions, eye height and camera.
var d
var lot
var household:int
var basis:Basis
var start:Vector3
var center:Vector3
var walk:Vector3
var view:String

func open(atlas,name:String):
	d=atlas.district
	atlas.automatic=false
	d.set_process_unhandled_input(false)
	d.set_physics_process(false)
	view=name
	var distance=INF
	for i in d.city_layout.lots.size():
		var house=d.city_layout.lots[i]
		var gap=house.entrance.distance_squared_to(Vector2(-128.,-89.))
		if house.angle!=.0:gap+=32000.
		if gap<distance:
			distance=gap
			household=i
	if OS.has_environment("HOME_INDEX"):household=OS.get_environment("HOME_INDEX").to_int()
	lot=d.city_layout.lots[household]
	basis=Basis(Vector3.UP,lot.angle)
	center=Vector3(lot.entrance.x,.0,lot.entrance.y)
	var who=d.townsfolk.resident_state(d.townsfolk.core_count+household)
	assert(Vector2(who.home_position.x,who.home_position.z).distance_to(lot.entrance)<.05)
	walk=basis*Vector3(6.75,.0,-3.22).normalized()
	start=center+basis*Vector3(-6.91,.0,4.56)
	d.third_person=view=="ward_third"
	d.start_walk(start)
	start=d.walker.position
	aim(.0)
	print("Home ",d.town_name," ",lot.id," ",who.name," entry ",center," size ",lot.size," from ",start)

func aim(u:float):
	var eye=d.walker.position
	var at=center+basis*Vector3(-.32+.5*u,.0,-.47)
	d.heading=atan2(eye.x-at.x,eye.z-at.z)
	d.elevation=.094+.092*sin(PI*u)-.058*u
	d.refresh_camera()

func move(dt:float,tick:int):
	var speed=smoothstep(.0,12.,tick)*(1.-smoothstep(125.,141.,tick))
	d.move_walker(walk*speed,dt,false)
	aim(clampf(tick/143.,.0,1.))

func frame(tick:int):
	assert(d.on_foot and d.camera.current and d.visible)
	if tick==142:
		var delta=d.walker.position-start
		print("Walked ",delta.length()," to ",d.walker.position," ground ",d.walk_height(start.x,start.z))
		assert(delta.length()>5.7)
	return tick>=143
