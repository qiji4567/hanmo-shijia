extends RefCounted
## Timed jaw aperture, lip rounding (negative = spread) and visible dental
## contact. Samples are in simulation seconds and do not require an audio track.
const Shapes=preload("res://atlas/speech_shapes.gd")
const VOWEL=[
	Vector3(.29,-.06,.08), Vector3(.53,-.19,.20), Vector3(.37,.73,.08),
	Vector3(.32,-.33,.36), Vector3(.19,-.69,.68), Vector3(.16,.95,.05)]
const REST=Vector3.ZERO
const INITIAL=[
	Vector3(.13,.0,.12), REST, Vector3(.056,-.14,.94), Vector3(.12,-.28,.69)]
const END=[
	REST, Vector3(.104,-.08,.32), Vector3(.16,.78,.04), Vector3(.14,-.58,.52)]
static var symbols:Dictionary={}
var times:=PackedFloat32Array()
var poses:=PackedVector3Array()
var duration:=.0
var breaths:=PackedVector2Array()

func key(t:float,p:Vector3):
	times.append(t)
	poses.append(p)

func prepare(text:String,voice:int):
	if symbols.is_empty():
		for id in Shapes.GROUPS:
			for c in Shapes.GROUPS[id]:
				symbols[c]=id
		for i in 10:
			symbols[str(i)]=symbols["零一二三四五六七八九"[i]]
	times.clear()
	breaths.clear()
	poses.clear()
	duration=.0
	key(.0,REST)
	var step:=.204/(1.+.091*sin(voice*3.13+.37))
	var count:=0
	var stress:=1.
	for c in text:
		if duration>4.2:break # the existing conversation closes at 4.5 s
		if "，、。？！…；：.!?, ".contains(c):
			var brief:=c in ["，","、",","," "]
			breaths.append(Vector2(duration,.41 if brief else 1.))
			duration+=.138 if brief else .255
			key(duration,REST)
			stress=1.
			continue
		var code:int=symbols.get(c,3)
		var start:=INITIAL[int(code/10)%10] as Vector3
		var core:=VOWEL[code%10] as Vector3
		var tail:=END[int(code/100)] as Vector3
		var span:=step*(1.+.12*stress+.084*sin(2.61*count+.43*voice))
		core.x*=.88+.12*stress+.096*sin(1.63*count+voice)
		if start.x!=.0:start.y+=core.y*.29
		if tail==REST:tail=core*Vector3(.49,.63,.55)
		# Ease neighbouring vowel shapes into one another. A bilabial onset
		# closes the mouth fully, even after a wide preceding vowel.
		key(duration+span*.14,start)
		key(duration+span*.55,core)
		key(duration+span*.92,tail)
		stress*=.43
		count+=1
		duration+=span
	duration+=.05
	key(duration,REST)

func sample(seconds:float)->Vector3:
	if seconds<=.0 or seconds>=duration:return REST
	var i:=clampi(times.bsearch(seconds),1,times.size()-1)
	return poses[i-1].lerp(poses[i],smoothstep(times[i-1],times[i],seconds))
