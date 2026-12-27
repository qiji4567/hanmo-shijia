extends RefCounted
## React to a walker in front of the counter. Sky views and a camera
## behind the seller do not draw their attention.
var target:=Vector3.INF
var attention:=0.
var direction:=Vector2.ZERO
var greeting:=0.
var nod:=0.
var line:=""
var spoken:=INF
var mouth:=0.
var accent:=0.

func update(body,dt:float):
	var active=false
	if target.is_finite():
		var delta:Vector3=target-body.to_global(Vector3(0.,1.58,0.))
		var local=body.global_basis.orthonormalized().inverse()*delta
		var arc=atan2(local.x,local.z)
		active=delta.length_squared()<14.44 and local.z>.52 and absf(arc)<1.12 and absf(local.y)<.95
		if active:
			direction=Vector2(clampf(-atan2(local.y,Vector2(local.x,local.z).length()),-.25,.31),clampf(arc,-.82,.82))
	greeting=greeting+dt if active else 0.
	attention=lerpf(attention,1. if active else 0.,1.-exp(-dt*(11. if active else 5.)))
	nod=smoothstep(.16,.48,greeting)*(1.-smoothstep(.48,.87,greeting))
	mouth=0.
	accent=0.
	if spoken>=0. and spoken<7.:
		var t=spoken
		for i in line.length():
			var mark=line[i]
			var pause=mark in ["，","。","、","！","？","…","；"," ","："]
			var duration=.24 if pause else .178+.043*sin(i*2.9+body.identifier)
			if t<duration:
				if not pause:
					var u=t/duration
					mouth=(.48+.21*sin(i*4.3))*smoothstep(.0,.36,u)*(1.-smoothstep(.52,1.,u))
					accent=.5+.5*sin(i*1.8)
				break
			t-=duration
