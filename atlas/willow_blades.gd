extends RefCounted
## Fine hanging leaves follow the actual sections of each twig. Their
## local axes and attachment are independent of the distant spray texture.
var surface:=SurfaceTool.new()
var count:=0

func _init():
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)

func leaflet(at:Vector3,phase:float,weight:float,angle:float,length:float,shade:float):
	var heading:=Vector3(cos(angle),0.,sin(angle))
	var across:=heading.cross(Vector3.UP)
	var torsion:=.52*sin(angle*3.11+phase)
	var start:=count
	for j in 5:
		var u:=j*.25
		var spine:=at+length*(heading*(.88*u-.46*u*u)+Vector3.DOWN*(.41*u+.55*u*u))
		var direction:=(heading*(.88-.92*u)+Vector3.DOWN*(.41+1.10*u)).normalized()
		var edge:=across.rotated(direction,torsion*(.36+.64*u))
		var normal:=direction.cross(edge).normalized()
		if normal.y<0.:normal=-normal
		var width:=length*.111*float([.04,.96,.83,.48,.016][j])
		for k in range(-1,2):
			surface.set_uv(Vector2(k,2.+u))
			surface.set_uv2(Vector2(weight,phase))
			surface.set_custom(0,Color(at.x,at.y,at.z,angle))
			surface.set_color(Color(shade,shade,shade))
			surface.set_normal((normal+.32*k*edge).normalized())
			surface.add_vertex(spine+edge*k*width-normal*absf(k)*width*.28)
			if j>0 and k>-1:
				for off in [-4,-3,0,-4,0,-1]:surface.add_index(count+off)
			count+=1
	assert(count-start==15)

func shoot(mid:Vector3,knee:Vector3,tail:Vector3,spur:Vector3,flex:float,phase:float):
	# The lower half of a four-step stem has a real joint at u=.75.
	# Interpolate its two spans separately so roots never leave the bark.
	for part in 3:
		var a:=mid if part!=1 else knee
		var b:=spur if part==2 else (tail if part==1 else knee)
		var w0:=.5625 if part==1 else .25
		var w1:=.83 if part==2 else (1. if part==1 else .5625)
		var amount:=clampi(ceili(a.distance_to(b)*36.),3,9)
		for i in amount:
			var u:=(i+.7)/amount
			var angle:=phase+part*1.13+2.39996*i
			var shade:=.71+.245*(.5+.5*cos(phase*17.+i*4.))
			var length:=(.040+.012*sin(angle*3.1))*(.75+.25*flex)
			leaflet(a.lerp(b,u),phase,flex*lerpf(w0,w1,u),angle,length,shade)

func finish()->ArrayMesh:
	return surface.commit()
