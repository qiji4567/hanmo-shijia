extends RefCounted
## Share turns between the people who have finished eating at this doorway.
## A seat is a fixed support. Only the shoulders, head, eyes and hands turn.
const PERIOD=3.28
static func available(r:Dictionary)->bool:
	return r.stage=="porch" and r.sitting and not r.eating and r.porch_time>=11. and r.has("stool")

static func prepare(body,r:Dictionary,rows:Array,t:float,world:Transform3D):
	body.partner=Vector3.INF
	body.chat_phase=-1.
	body.speaking_turn=false
	if not available(r):return
	var group=[]
	for other in rows:
		if other.home.origin==r.home.origin and available(other):group.append(other)
	if group.size()<2:return
	var clock=t+absf(r.home.origin.x*.29+r.home.origin.z*.61)
	var active=posmod(floori(clock/PERIOD),group.size())
	var speaker=group[active]
	var talking=speaker.row[0]==r.row[0]
	var other=group[(active+1)%group.size()] if talking else speaker
	var target:Vector3=other.stool.position+other.stool.basis*Vector3(0.,1.176,.136)
	body.partner=world*target
	body.chat_phase=fposmod(clock,PERIOD)
	body.speaking_turn=talking
	r.action="坐在檐下同邻座说话" if talking else "坐着听邻座说话"
	r.row[0].set_meta("activity",r.action)
