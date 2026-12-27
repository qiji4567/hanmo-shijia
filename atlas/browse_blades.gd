extends MeshInstance3D
## A mouthful exists only after a positive change to the local crop map.
## In bind coordinates the stems cross the lips along +/- Z, not the nose.
static var blades:ArrayMesh
var material:=ShaderMaterial.new()
var age:=0.
var length_left:=0.
var previous_gap:=0.
var side:=1.
var bites:=0
var season:=-1

func _init():
	name="Browse"
	# Already attached using the jaw and skull transforms, never skin again.
	skeleton=NodePath("")
	visibility_range_end=8.
	visibility_range_end_margin=.4
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if blades==null:blades=build()
	mesh=blades
	material.shader=preload("res://atlas/browse_blades.gdshader")
	material_override=material
	hide()

static func build()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vertices:=0
	for i in 9:
		var signum:=1. if i%2==0 else -1.
		var reach:=.154+.082*(.5+.5*sin(3.41*i+.2))
		var curl:=.039*sin(i*8.3)
		var skew:=.054*cos(i*4.2)
		for j in 9:
			var u:=j/8.
			var p:=Vector3(skew*u*u+.006*u,curl*u+.015*sin(PI*u),signum*reach*u)
			var width:=(.0057+.0017*sin(i*2.3))*(1.-.97*pow(u,3.))
			var across:=Vector3(cos(i*.8+u*1.48),sin(i*.8+u*1.48),0.)
			var normal:=across.cross(Vector3.BACK)*signum
			for k in 3:
				st.set_normal(normal)
				st.set_uv(Vector2(k*.5,u))
				st.set_color(Color(.73+.19*sin(i),.71+.17*cos(i),.68,.99))
				st.add_vertex(p+across*width*(k-1)+normal*(width*.28 if k==1 else 0.))
				if j>0 and k>0:
					for index in [-4,-3,0,-4,0,-1]:st.add_index(vertices+index)
				vertices+=1
	return st.commit()

func take(gap:float,phase:float,remaining:float):
	if visible:return
	bites+=1
	side=1. if sin(phase+2.41*bites)>0. else -1.
	length_left=lerpf(.76,1.,remaining)
	age=0.
	previous_gap=gap
	show()

func follow(upper:Transform3D,lip:Vector3,dt:float,gap:float,quarter:int):
	age+=dt
	# Each closing stroke draws in more of each ribbon. Relaxing the
	# mandible cannot push it back out. A pause freezes the bite.
	if dt>0.:length_left-=.32*dt+.236*maxf(0.,previous_gap-gap)
	previous_gap=gap
	if length_left<=0.:
		hide()
		return
	if quarter!=season:
		season=quarter
		material.set_shader_parameter("straw",clampf(float(season-1)*.44,0.,.88))
	var skull:=upper.basis.orthonormalized()
	var axes:=skull.rotated(skull.y,side*.105)
	var wiggle:=.055*sin(10.*age+side)+.12*side*gap
	axes=axes.rotated(axes.x.normalized(),wiggle)
	var draw:=smoothstep(0.,.13,age)*length_left
	var scale3:=Vector3(.46+.54*draw,.46+.54*draw,maxf(.05,draw))
	transform=Transform3D(axes.scaled_local(scale3),lip)
