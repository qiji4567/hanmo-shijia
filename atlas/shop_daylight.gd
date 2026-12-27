extends RefCounted
## Broad diffuse approximation of the street opening and its reflection
## off the limewashed rear wall. The sun still casts the actual shadows.
var rooms:Array[Dictionary]=[]
var shutter:Node3D
var opposite:Node3D

func nearest(point:Vector3)->Node3D:
	if is_instance_valid(opposite) and opposite.beside(point):return opposite
	return shutter

func source(parent:Node3D,label:String,from:Vector3,target:Vector3,reach:float,degrees:float)->SpotLight3D:
	var l:=SpotLight3D.new()
	l.name=label
	l.position=from
	l.basis=Basis.looking_at(target-from,Vector3.UP)
	l.spot_range=reach
	l.spot_attenuation=1.
	l.spot_angle=degrees
	l.spot_angle_attenuation=.65
	l.light_specular=.45
	l.light_energy=.0
	l.shadow_enabled=false
	l.visible=false
	parent.add_child(l)
	return l

func build(parent:Node3D,land,sites:Array):
	for site:Dictionary in sites:
		if site.id=="guesthouse" and land.has_meta("guest_shutter"):shutter=land.get_meta("guest_shutter")
		if site.id=="guesthouse" and land.has_meta("opposite_shutter"):opposite=land.get_meta("opposite_shutter")
		var frame:=Node3D.new()
		frame.name="Daylight_"+str(site.id)
		parent.add_child(frame)
		var p:Vector2=site.building
		var w:float=site.size.x
		var d:float=site.size.y
		frame.transform=Transform3D(Basis(Vector3.UP,site.angle),Vector3(p.x,land.height_at(p.x,p.y),p.y))
		var jamb:=Vector3(w*.11,2.53,d*.485)
		var bounce:=Vector3(w*.027,2.29,-d*.405)
		var sky:=source(frame,"Street",jamb,Vector3(0.,.76,-1.8),d*1.23,73.)
		var wall:=source(frame,"Limewash",bounce,Vector3(-w*.07,.81,1.86),d*1.29,72.)
		rooms.append({"center":frame.position,"axis":frame.basis.z,"sky":sky,"wall":wall})

func illuminate(viewer:Vector3,heavens:Dictionary,cloud:float,precip:float=.0):
	var sun:Vector3=heavens.sun_dir
	var daylight:float=heavens.daylight
	var clear:=1.-clampf(cloud,.0,1.)
	for window in [shutter,opposite]:
		if not is_instance_valid(window):continue
		var ramp=1.-smoothstep(23.,39.,viewer.distance_to(window.global_position))
		var incidence=maxf(.0,-sun.dot(window.global_basis.z))*clear
		window.daylight(daylight,incidence,precip,ramp)
		# Staff in distant districts can prepare rooms off camera. Within
		# sight the wood is only moved by hands, even when weather changes.
		if not window.staffed and not window.occupied and ramp==.0 and window.fractions.x!=window.target:
			window.slide(Vector2.ONE*window.target)
	var sunset:=1.-smoothstep(.03,.48,sun.y)
	var sky_tint:=Color("#d1e5ff").lerp(Color("#e3e7e9"),cloud)
	var clay:=Color("#ffebd1").lerp(Color("#ffc395"),sunset*clear)
	for room in rooms:
		var d:=viewer.distance_squared_to(room.center)
		var incident:=daylight*(1.-smoothstep(23.*23.,39.*39.,d))
		var sky:SpotLight3D=room.sky
		var wall:SpotLight3D=room.wall
		var lit:=incident>.002
		if lit!=sky.visible:
			sky.visible=lit
			wall.visible=lit
		if not lit:continue
		var inside:=maxf(.0,sun.dot(room.axis))*clear
		sky.light_color=sky_tint
		wall.light_color=clay
		sky.light_energy=incident*(1.61+.47*clear)
		wall.light_energy=incident*(1.28+.71*clear+1.14*inside)
