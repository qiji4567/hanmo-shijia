extends RefCounted

# All points in this mesh builder are metres. Lofts use X as the animal's
# forward axis so shoulder/hip rings can keep their own widths and heights.
var surface := SurfaceTool.new()

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish() -> ArrayMesh:
	surface.generate_normals()
	surface.index()
	return surface.commit()

func tri(a:Vector3,b:Vector3,c:Vector3,tint:Color) -> void:
	for point in [a,b,c]:
		surface.set_color(tint)
		surface.add_vertex(point)

func loft(sections:Array, upper:Color, lower:Color, sides:=12) -> void:
	for i in range(sections.size()-1):
		var a:Vector4=sections[i]
		var b:Vector4=sections[i+1]
		for j in sides:
			var u=j*TAU/sides
			var v=(j+1)*TAU/sides
			var p=Vector3(a.x,a.y+cos(u)*a.z,sin(u)*a.w)
			var q=Vector3(a.x,a.y+cos(v)*a.z,sin(v)*a.w)
			var r=Vector3(b.x,b.y+cos(u)*b.z,sin(u)*b.w)
			var s=Vector3(b.x,b.y+cos(v)*b.z,sin(v)*b.w)
			var tint=lower.lerp(upper,smoothstep(-.8,.4,cos((u+v)*.5)))
			tri(p,r,q,tint)
			tri(r,s,q,tint)

func tube(a:Vector3,b:Vector3,ra:float,rb:float,tint:Color,sides:=7) -> void:
	var axis=(b-a).normalized()
	var ref=Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT
	var left=axis.cross(ref).normalized()
	var side=axis.cross(left)
	for i in sides:
		var u=left*cos(i*TAU/sides)+side*sin(i*TAU/sides)
		var v=left*cos((i+1)*TAU/sides)+side*sin((i+1)*TAU/sides)
		tri(a+ra*u,b+rb*u,a+ra*v,tint)
		tri(a+ra*v,b+rb*u,b+rb*v,tint)

func ellipsoid(at:Vector3,r:Vector3,tint:Color,sides:=10) -> void:
	for j in 6:
		var az=-PI*.5 + j*PI/6
		var bz=az+PI/6
		for k in sides:
			var u=k*TAU/sides
			var v=(k+1)*TAU/sides
			var a=at+Vector3(cos(az)*cos(u),sin(az),cos(az)*sin(u))*r
			var b=at+Vector3(cos(bz)*cos(u),sin(bz),cos(bz)*sin(u))*r
			var c=at+Vector3(cos(az)*cos(v),sin(az),cos(az)*sin(v))*r
			var d=at+Vector3(cos(bz)*cos(v),sin(bz),cos(bz)*sin(v))*r
			tri(a,c,b,tint)
			tri(b,c,d,tint)


