extends RefCounted
## Visual traits only. A pair of colour and pattern variants per animal is
## derived from the enduring campaign identity and the two recorded parents.
## Old saves need no new fields. The population RNG is untouched.
const TONE:={
	"河西草甸":Vector3(1.13,1.27,1.34),
	"北地林缘":Vector3(.80,.87,.99),
	"中原林缘":Vector3(1.,1.,1.),
	"江南林地":Vector3(1.08,.93,.84),
	"南岭常绿林":Vector3(.97,.76,.69)
}
var seed_value:=0
var region:=""
var pairs:Array=[]
func refresh(pop:Dictionary) -> void:
	var habitat:String=pop.get("range_state",{}).get("habitat","中原林缘")
	if seed_value!=pop.seed_value or region!=habitat or pop.animals.size()<pairs.size():
		pairs.clear()
		seed_value=pop.seed_value
		region=habitat
	for i in range(pairs.size(),pop.animals.size()):
		var a:Dictionary=pop.animals[i]
		var pair:=[variant(i,a.mother,0),variant(i,a.father,1)]
		pairs.append(pair)

func variant(id:int,parent:int,side:int) -> Vector3:
	var key:=hash([seed_value,id,side,7823])
	if parent>=0 and parent<id:return pairs[parent][key&1]
	# Three channels control coat value, distance between spots and the
	# width of the darker stripe following the spine.
	return Vector3(key&255,(key>>8)&255,(key>>16)&255)/127.5-Vector3.ONE

func appearance(id:int) -> Vector3:
	return (pairs[id][0]+pairs[id][1])*.5

func apply(rig,id:int) -> void:
	var traits:=appearance(id)
	var tint:Vector3=TONE.get(region,Vector3.ONE)
	rig.coat.set_shader_parameter("pelt_tone",tint*(1.+traits.x*.24))
	rig.coat.set_shader_parameter("mark_scale",Vector2(1.+traits.y*.35,1.+traits.z*.46))
