extends RefCounted
## Both meadow snags share one surface. Only unloaded shoots bend in gusts.
var mesh:=SurfaceTool.new()
var count:=0

func _init():
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)

func limb(path:PackedVector3Array,radii:PackedFloat32Array,sides:int,flex:=false)->void:
	var axis:=(path[-1]-path[0]).normalized()
	var right:=axis.cross(Vector3.UP if absf(axis.y)<.85 else Vector3.RIGHT).normalized()
	var length:=0.
	var seed:=path[0].dot(Vector3(1.1,3.4,.78))
	for i in path.size():
		if i>0:length+=path[i-1].distance_to(path[i])
		var tangent:=(path[mini(path.size()-1,i+1)]-path[maxi(0,i-1)]).normalized()
		right=(right-tangent*tangent.dot(right)).normalized()
		var up:=tangent.cross(right)
		var weight:=pow(float(i)/(path.size()-1),2.) if flex else 0.
		for j in sides+1:
			var u:=float(j)/sides
			var a:=u*TAU
			var n:=cos(a)*right+sin(a)*up
			var flute:=sin(5.*a+seed+length*.71)*.061+sin(a*3.+seed)*.04
			mesh.set_normal(n)
			mesh.set_uv(Vector2(u*maxf(.16,radii[0]*9.),length*1.28))
			mesh.set_uv2(Vector2(weight,seed))
			mesh.set_color(Color(.86+flute,.79+flute,.69+flute))
			mesh.add_vertex(path[i]+n*radii[i]*(1.+flute))
			if i>0 and j>0:
				var prev:=count-sides-1
				for k in [prev-1,count-1,count,prev-1,count,prev]:mesh.add_index(k)
			count+=1

func stem(base:Vector3,fork:Vector3)->void:
	var top:=fork+Vector3(-.25,1.8,-.4)
	limb([base-Vector3.UP*.12,base+Vector3(.06,.28,.04),base+Vector3(.26,1.3,-.14),
		fork-Vector3.UP*.46,fork+Vector3.UP*.29,fork+Vector3(-.21,.94,-.15),top,top+Vector3(-.02,.08,.02)],
		[.34,.221,.18,.153,.127,.085,.039,.002],16)
	for i in 5:
		var d:=Vector3.RIGHT.rotated(Vector3.UP,1.26*i)
		limb([base+Vector3.UP*.47,base+d*.28+Vector3.UP*.08,base+d*.74-Vector3.UP*.045],[.115,.088,.01],7)
		var p:=fork+Vector3(-.21,.94,-.15)
		var q:=p+d*(.35+i*.06)+Vector3.UP*(.11+.07*i)
		limb([p,q,q+d*.24+Vector3.UP*.32,q+d*.42+Vector3.UP*.39],[.034,.022,.011,.002],7,true)

func arm(base:Vector3,d:Vector3,rank:int)->Vector3:
	var side:=Vector3(-d.z,0,d.x)
	var bend:=base+d*(.95+.24*sin(rank*2.8))+Vector3.UP*(.41+.16*sin(rank*1.7))
	var seat:=bend+d*.57
	var knuckle:=base+d*.43+side*(.13*cos(rank*2.))+Vector3.UP*(.12+.085*sin(rank*3.7))
	limb([base,knuckle,bend,bend+d*.19,seat-d*.17,seat+d*.16,seat+d*.32],
		[.096,.068,.052,.041,.025,.025,.021],10)
	var end:=seat+d*.32
	for signum in [-1.,1.]:
		var fan:Vector3=d*.48+side*signum*.28
		var tip:=end+fan*.63+Vector3.UP*(.085+.11*cos(rank+signum))
		limb([end,tip,tip+fan*.47+Vector3.UP*.24,tip+fan*.72+Vector3.UP*.27],[.021,.013,.007,.001],6,true)
	var spur:=knuckle+side*.31+Vector3.UP*.29
	limb([knuckle,spur,spur+side*.22+d*.12+Vector3.UP*.11],[.034,.016,.002],7,true)
	return seat

func finish()->ArrayMesh:
	return mesh.commit()
