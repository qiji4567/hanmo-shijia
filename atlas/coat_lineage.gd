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
	tint*=preload("res://atlas/country_cervids.gd").TINT[rig.cervid]
	rig.coat.set_shader_parameter("pelt_tone",tint*(1.+traits.x*.24))
	rig.coat.set_shader_parameter("mark_scale",Vector2(1.+traits.y*.35,1.+traits.z*.46))

# Art direction for five game habitats. Neither species identity nor AI
# difficulty depends on the visual variation. The first two wolves are the
# resident adults and litter indices are local to a particular spring.
const PACK_TONE:={
	"河西草甸":Vector3(1.24,1.08,.84),
	"北地林缘":Vector3(1.03,1.13,1.27),
	"中原林缘":Vector3(1.00,.99,.96),
	"江南林地":Vector3(.93,.86,.81),
	"南岭常绿林":Vector3(.78,.71,.67)
}

func pack_pair(index:int,year:int) -> Array[Vector3]:
	var pair:Array[Vector3]=[]
	for parent in 2:
		if index<2:
			var value:=hash([seed_value,"狼",index,parent])
			pair.append(Vector3(value&255,(value>>8)&255,(value>>16)&255)/127.5-Vector3.ONE)
		else:
			var copy:=hash([seed_value,"窝",year,index,parent])&1
			pair.append(pack_pair(parent,year)[copy])
	return pair

func dress_pack(member:Dictionary,index:int,year:int) -> void:
	var identity:=Vector3i(seed_value,index,year if index>=2 else -1)
	if member.get("coat_key")==identity and member.get("habitat")==region:return
	var pair:=pack_pair(index,year)
	var pattern:Vector3=(pair[0]+pair[1])*.5
	var coat:ShaderMaterial=member.rig.coat
	var tint:Vector3=PACK_TONE.get(region,Vector3.ONE)
	coat.set_shader_parameter("pelt_tone",tint*(1.+.18*pattern.x))
	coat.set_shader_parameter("wolf_family",pattern)
	member.coat_key=identity
	member.habitat=region
