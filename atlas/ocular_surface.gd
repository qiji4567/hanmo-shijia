extends MeshInstance3D
## Pair of mobile lids and exposed corneal caps fitted to the resident's
## own facial mesh. All dimensions are in head space, in metres.
const Wardrobe=preload("res://atlas/wardrobe.gd")
const COLUMNS=44
const HALF=.0151
const CENTER=.035
const TOP=.0136
const BOTTOM=.0122
const CORNEA=.0117
const ROW=97
static var by_face={}
var iris:=Vector4.ZERO
var prior:=-INF
var level:=.0
var seed:=.0
var eyelid:=.0

# Intersect the column with the rendered front of the cheek, using the same
# diagonal as the underlying facial triangles. The mouth has separate rows.
static func depth(points:PackedVector3Array,at:Vector2)->float:
	var j=0
	while j<points.size()/ROW-2 and points[(j+1)*ROW].y<at.y:j+=1
	var base=j*ROW
	var v=inverse_lerp(points[base].y,points[base+ROW].y,at.y)
	var lo=55
	var hi=89
	while hi-lo>1:
		var mid=(hi+lo)>>1
		if lerpf(points[base+mid].x,points[base+mid+ROW].x,v)<at.x:lo=mid
		else:hi=mid
	var a=points[base+lo]
	var b=points[base+hi]
	var c=points[base+lo+ROW]
	var d=points[base+hi+ROW]
	if at.x<lerpf(b.x,c.x,v):
		var x=(at.x-lerpf(a.x,c.x,v))/(b.x-a.x)
		return lerpf(a.z,c.z,v)+x*(b.z-a.z)
	var x=(at.x-lerpf(b.x,d.x,v))/(d.x-c.x)
	return lerpf(b.z,d.z,v)+x*(d.z-c.z)

static func fit_mesh(source:Mesh,level_y:float):
	if by_face.has(source):return by_face[source]
	var samples=source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	var origin=0
	for s in [-1,1]:
		var columns=[]
		for k in COLUMNS+1:
			var u=(float(k)/COLUMNS-.5)*2.75
			var x=s*(CENTER+u*HALF)
			var y=level_y+u*.00110-.00035
			var z=depth(samples,Vector2(x,y))
			var top=depth(samples,Vector2(x,y+TOP))
			var bottom=depth(samples,Vector2(x,y-BOTTOM))
			columns.append(Color(y,z,top,bottom))
		for layer in [0,1,-1]:
			var rows=10 if layer==0 else 8
			for j in rows+1:
				var v=j/float(rows)
				for k in COLUMNS+1:
					var u=(float(k)/COLUMNS-.5)*2.75
					var fit=columns[k]
					var x=s*(CENTER+u*HALF)
					var dy=lerpf(-.004,.005,v) if layer==0 else layer*lerpf(.004,.013,v)
					var d=columns[mini(k+1,COLUMNS)].g-columns[maxi(0,k-1)].g
					var dx=HALF*2.75*(1. if k==0 or k==COLUMNS else 2.)/COLUMNS
					var normal=Vector3(s*d/dx,(fit.b-fit.a)/(TOP+BOTTOM),-1.).normalized()
					st.set_normal(normal)
					st.set_custom(0,fit)
					st.set_uv(Vector2(u,v))
					st.set_uv2(Vector2(layer,s))
					st.add_vertex(Vector3(x,fit.r+dy,fit.g))
			var stride=COLUMNS+1
			for j in rows:
				for k in COLUMNS:
					var a=origin+j*stride+k
					# Mirroring the two eyes and folding the lower lid down
					# each reverse the tangent frame. Keep the front facing out.
					var order=[a,a+1,a+stride,a+1,a+stride+1,a+stride]
					if (s<0)!=(layer<0):order.reverse()
					for index in order:st.add_index(index)
			origin+=(rows+1)*stride
	var patch=st.commit()
	by_face[source]=patch
	return patch

static func attach(face:MeshInstance3D):
	var m=face.material_override as ShaderMaterial
	if not m or not m.get_shader_parameter("faces"):return null
	var pair=new()
	pair.name="Eyelids"
	pair.level=m.get_shader_parameter("levels").y
	pair.mesh=fit_mesh(face.mesh,pair.level)
	pair.seed=face.get_meta("blink_seed",.5)
	pair.extra_cull_margin=.01
	pair.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var finish=ShaderMaterial.new()
	finish.shader=preload("res://atlas/ocular_surface.gdshader")
	for key in ["faces","eyes","features","levels","complexion"]:
		finish.set_shader_parameter(key,m.get_shader_parameter(key))
	finish.set_shader_parameter("variation",pair.seed)
	pair.material_override=finish
	face.add_child(pair)
	pair.visible=false
	face.set_meta("eyelids",pair)
	return pair

func enable(face:MeshInstance3D,on:bool):
	if visible==on:return
	visible=on
	Wardrobe.set_motion(face,&"inset_eyes",1. if on else .0)
	prior=-INF

func look(t:float,closure:float,side:float,down:float,target:Vector3):
	var desired=Vector4.ZERO
	# A low work surface can be below or just behind the plane of the
	# raised face. Keep the correct bearing during the first part of
	# the nod instead of losing the target for several frames.
	var focused=target.is_finite() and (target.z<-.107 or target.y<-.094)
	for j in 2:
		var s=j*2.-1.
		var offset=Vector2(side*.00345,-down*.00415)
		if focused:
			var to_mark=target-Vector3(CENTER*s,level,-.069)
			to_mark.z=minf(-.038,to_mark.z)
			var ray=to_mark.normalized()
			offset=Vector2(ray.x,ray.y)*CORNEA
			offset.x+=.00018*sin(4.7*t+TAU*seed)
			offset=offset.limit_length(.00552)
		desired[2*j]=clampf(offset.x,-.0054,.0054)
		desired[2*j+1]=clampf(offset.y,-.0043,.0035)
	var dt=t-prior
	if dt>.16 or dt<.0:iris=desired
	elif dt>.0:iris=iris.lerp(desired,1.-exp(-dt*27.))
	prior=t
	eyelid=closure
	material_override.set_shader_parameter("iris",iris)
	material_override.set_shader_parameter("blink",closure)
