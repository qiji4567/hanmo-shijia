extends RefCounted
const Wardrobe=preload("res://atlas/wardrobe.gd")
const Detail=preload("res://atlas/ocular_surface.gd")
## Every pair of lids shares one clock. The texture and skin displacement
## receive exactly the same closure at the same instant.
static func seed_for(person:Dictionary)->float:
	return float(hash([person.get("name","行者"),person.age,person.get("voice",0),person.get("form",0)])%9973)/9973.

static func closure(t:float,seed:float):
	var span=3.32+seed*1.72
	var phase=fposmod(t+.17+seed*4.27,span*3.)
	var index=floori(phase/span)
	var x=phase-index*span-[.27,.016,.66][index]
	var quick=.063+.016*seed
	var blink=smoothstep(0.,quick,x)*(1.-smoothstep(quick+.021,quick+.154,x))
	if index==2 and seed>.63:
		blink=maxf(blink,.92*smoothstep(.31,.375,x)*(1.-smoothstep(.39,.511,x)))
	return blink

static func fit(face:MeshInstance3D,person:Dictionary):
	face.set_meta("blink_seed",seed_for(person))
	Wardrobe.set_motion(face,&"lid_drop",0.)
	Wardrobe.set_motion(face,&"pursuit",0.)
	Wardrobe.set_motion(face,&"inset_eyes",0.)

static func release(face:MeshInstance3D):
	if face.has_meta("eyelids"):face.get_meta("eyelids").enable(face,false)

static func present(face:MeshInstance3D,t:float,attention:float=0.,down:float=0.,target:=Vector3.INF):
	var seed:float=face.get_meta("blink_seed",.52)
	var closed=closure(t,seed)
	var phase=(t+seed*4.81)*1.57
	var seek=sin(phase*.76)*.17+.25*tanh(4.2*sin(phase+.21*cos(phase*1.42)))
	var turn=clampf(attention+seek,-1.,1.)*(1.-closed)
	if closed!=0. or face.get_meta("closing",false):
		Wardrobe.set_motion(face,&"lid_drop",closed)
		face.set_meta("closing",closed>.0)
	Wardrobe.set_motion(face,&"pursuit",turn)
	if down!=0. or face.get_meta("lowered",false):
		Wardrobe.set_motion(face,&"gaze_down",clampf(down,-1.,1.)*(1.-closed))
		face.set_meta("lowered",down!=0.)
	var camera=face.get_viewport().get_camera_3d() if face.is_inside_tree() else null
	var detail=face.get_meta("eyelids") if face.has_meta("eyelids") else null
	var limit=5.7 if detail and detail.visible else 4.9
	if not camera or camera.global_position.distance_squared_to(face.global_position)>limit*limit:
		if detail:detail.enable(face,false)
		return
	if not detail:detail=Detail.attach(face)
	if detail:
		detail.enable(face,true)
		detail.look(t,closed,turn,down,face.to_local(target) if target.is_finite() else Vector3.INF)
