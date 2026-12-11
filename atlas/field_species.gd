extends RefCounted

const Builder = preload("res://atlas/animal_mesh_builder.gd")
const Fauna = preload("res://atlas/field_fauna.gd")
# Label, observation, viewing distance (m), focus height above the mesh origin (m).
const ENTRIES = {
	"hare": ["草兔","长耳尖呈黑褐色。蹲伏时前腿收在胸下，后腿折叠在身体两侧。",2.1,.24],
	"pika": ["鼠兔","耳廓短圆，尾巴藏在绒毛里。留意石缝旁一动一停的小身影。",1.1,.11],
	"boar": ["野猪","看肩背上隆起的鬃毛和朝前伸出的吻部。",4.5,.54],
	"fox": ["沙狐","尖耳、细吻和蓬松的尾巴在低矮沙丘前很醒目。",1.9,.33],
	"mushroom": ["层孔菌","一层层扇形菌盖沿着倒木侧面长出，边缘比中心浅。",1.2,.21],
	"butterfly": ["菜粉蝶","白色翅面带有深色斑点。停栖时两翅合拢在背部。",.65,.01],
	"dragonfly": ["蜻蜓","两对狭长的翅从胸部分别伸出，悬停时腹部几乎水平。",.65,.01],
	"vetch": ["野豌豆","小叶成对排列，卷须攀住邻近的草茎，花朵聚在叶腋。",1.15,.23],
	"alpine": ["垫状点地梅","枝叶贴着地面形成低矮的垫子，淡色小花散布在垫面。",1.15,.08],
	"tamarisk": ["柽柳","细密的枝梢上生着鳞片般的小叶。",3.0,.68],
	"cattail": ["香蒲","从狭长叶片间找直立的深褐色圆柱形花序。",3.,.74],
	"duckweed": ["浮萍","水面上的绿色小片由短柄相连，根垂在叶状体下方。",.75,.01],
	"mallard": ["绿头鸭","雄鸭颈间有窄白环，绿头和栗色前胸在水面上很容易辨认。",1.55,.15],
	"gull": ["海鸥","看长而尖的翼梢和浅灰色背羽，盘旋时两翼平展。",4.,.06],
	"fish": ["鲤鱼","留意浮上水面的背鳍和鱼群转身留下的波纹。",3.6,.06],
	"deer": ["梅花鹿","侧腹的浅色斑点在树影间断续出现。靠近时，鹿会抬头警戒。",6.,.72],
	"wader": ["涉禽","观察长脚与长喙。白天可见飞过水岸，入夜后回落岸边。",4.,.14],
	"pheasant": ["雉鸡","留意雄鸟的红色脸颊和拖在身后的长尾。",3,0.3],
	"muntjac": ["赤麂","体型比梅花鹿小，雄兽有短角。",4,0.45],
	"macaque": ["猕猴","在林缘找结伴活动的猴群和卷曲的尾巴。",3.5,0.36],
	"tit": ["大山雀","留意黑色头顶和白颊。",1.6,0.08],
	"sparrow": ["树麻雀","栗色头顶与白颊上的黑斑是辨认线索。",1.5,0.07],
	"quail": ["鹌鹑","缩短的尾巴和贴地活动的轮廓容易被草叶遮住。",1.6,0.11],
	"weasel": ["黄鼬","细长的身躯和低垂的长尾掠过草地。",2.1,0.14],
	"blue_sheep": ["岩羊","山坡上的灰褐色羊群常用弯角和深色腿纹辨认。",6,0.68],
	"yak": ["野牦牛","宽肩和垂向腿侧的长毛让轮廓显得厚重。",8,1.1],
	"snowcock": ["藏雪鸡","留意岩坡间缓步前行的灰褐色地栖鸟。",3,0.23],
	"gazelle": ["鹅喉羚","浅色腹部与细长的腿在开阔地很显眼。",5,0.54],
	"jerboa": ["三趾跳鼠","依靠细长后腿跳行，长尾帮助保持平衡。",1.2,0.1],
	"sandgrouse": ["毛腿沙鸡","留意沙褐色的鸟群和尖长的尾羽。",2.5,0.12],
	"egret": ["白鹭","白羽、黑脚，涉水时常伸长颈部。",4.5,0.56],
	"teal": ["绿翅鸭","体型比绿头鸭小，留意翅上的绿色翼镜。",2.3,0.13],
	"frog": ["黑斑侧褶蛙","湿草间的蛙背上有成列的深色斑块。",0.9,0.04],
	"crucian": ["鲫鱼","侧身较扁而高，转向时银灰色的鳞片会反光。",2.8,0.03],
	"grass_carp": ["草鱼","鱼身较长，背部色深，常在缓水里游动。",3.8,0.04],
	"silver_carp": ["鲢鱼","留意银白色的鱼身和较低的眼位。",4,0.04],
	"anchovy": ["日本鳀","狭长的银色小鱼会成群转向。",3,0.02],
	"mackerel": ["日本鲭","背上的深色条纹在鱼群翻转时露出。",4,0.04],
	"yellow_croaker": ["小黄鱼","浅黄的腹部和鳍缘在浅层水面下闪动。",3,0.03],
	"tern": ["普通燕鸥","急转时能看到叉形尾和尖长的翼。",4,0.08],
	"zebra": ["平原斑马","黑白条纹随个体而异，常成群在草原上活动。",8,1.05],
	"wildebeest": ["蓝角马","肩部高，角向外展开，草地上常可见到一队。",8,1],
	"meerkat": ["狐獴","族群里常有个体直起上半身警戒。",2.2,0.15],
	"flamingo": ["大红鹳","浅粉色羽毛配长腿，低头时用弯喙滤食。",5,0.7],
	"lemur": ["环尾狐猴","黑白相间的长尾随队伍在灌丛里穿行。",3,0.33],
	"bison": ["美洲野牛","肩部隆起，头颈上覆有深色厚毛。",9,1.25],
	"pronghorn": ["叉角羚","颈侧的白纹和短叉角在开阔草地上很醒目。",6,0.73],
	"caribou": ["驯鹿","留意宽蹄和分叉的角。",7,0.9],
	"prairie_dog": ["黑尾草原犬鼠","洞口周围常看到几只小兽前后探身。",2,0.16],
	"capybara": ["水豚","眼鼻靠近头顶，亲近水岸，常结成小群。",5,0.49],
	"guanaco": ["原驼","长颈与浅色腹部在安第斯山地很容易辨认。",6,0.87],
	"macaw": ["绯红金刚鹦鹉","红色体羽与蓝黄翼羽在树冠上方很醒目。",3,0.09],
	"roe": ["欧洲狍","林缘的个体短尾，遇惊时露出浅色臀斑。",5,0.6],
	"chamois": ["岩羚羊","山坡上留意眼侧的深纹和向后弯的角。",5,0.62],
	"starling": ["紫翅椋鸟","成群飞过时，翅面会随转向显出不同的光泽。",2.7,0.1],
	"kangaroo": ["东部灰大袋鼠","长尾、粗壮后腿与较短的前臂很醒目。",5,0.7],
	"wallaroo": ["岩大袋鼠","留意岩坡间结伴出现的深灰色身影。",4,0.47],
	"emu": ["鸸鹋","有长颈和长腿，粗糙的灰褐色羽毛垂在体侧。",6,0.95],
	"cockatoo": ["葵花凤头鹦鹉","白羽和黄色的竖冠醒目，常结伴飞行。",3,0.13],
	"adelie": ["阿德利企鹅","直立的黑白身形和眼周的浅色环容易辨认。",4,0.34],
	"herring": ["大西洋鲱","银色鱼群在近表层活动时会一起转向。",3.4,0.03],
	"sardine": ["太平洋沙丁鱼","鱼身发银光，背侧有一列深色斑点。",3,0.03],
	"skipjack": ["鲣鱼","纺锤形鱼身适合迅速穿梭，腹侧可见深色纵纹。",5,0.06],
	"krill": ["南极磷虾","半透明的小虾结成群，透出淡粉色。",1.6,0.02],
	"arctic_cod": ["北极鳕","短而分开的背鳍在浅层摆动。",3,0.03],
	"goose": ["灰雁","灰褐色的雁群在水边停歇，颈比普通野鸭长。",3.5,0.24],
	"chital": ["花鹿","身上的白斑和林缘成群活动的习性很醒目。",6,0.78],
	"peafowl": ["蓝孔雀","雄鸟的蓝色颈羽和拖在身后的长尾很醒目。",4,0.47],
	"muskox": ["麝牛","短角和垂近地面的厚毛适合从远处辨认。",7,0.89],
	"petrel": ["南极鹱","有褐色翼背和浅色翼下，常掠过冷水。",4,0.1],
	"crab": ["中华绒螯蟹","留意螯上的绒毛，靠近岸边时它会横向挪动。",1.3,0.07],
	"buffalo": ["非洲水牛","留意厚重肩背与向内弯的角。牛群常在草地与水源之间来往。",9,1.2],
	"thomson_gazelle": ["汤氏瞪羚","浅色腹部与细长腿在开阔短草地上很醒目。",5,0.5],
	"lion": ["非洲狮","母狮亲族常一同活动。留意肩背的浅金色皮毛和低伏接近的姿态。",8,0.85],
	"hyena": ["斑鬣狗","肩高于臀，斑点散布体侧。氏族成员可分头远行后再回巢区。",6,0.7],
	"gaur": ["印度野牛","体型高大，脊背隆起，常见于林缘与草地之间。",9,1.35],
	"tiger": ["孟加拉虎","橙黄皮毛上的黑色条纹可辨个体。成年虎多独行。",8,0.9],
	"dhole": ["豺","赤褐色犬科动物成群协作，留意细长身躯与黑尖尾。",5,0.55],
	"amur_tiger": ["东北虎","体型较大的虎，条纹间距较宽。需要连通林地与足够猎物。",9,1.0],
	"amur_leopard": ["东北豹","比虎纤细，斑纹偏圆。与虎的活动区可重叠但出现时段有别。",7,0.75],
	"siberian_roe": ["西伯利亚狍","林缘的中型鹿类，短尾，受惊时露出浅色臀斑。",5,0.58],
	"elk": ["北美马鹿","夏季多在山地草甸成群，留意较长的颈与分枝的角。",8,1.1],
	"wolf": ["灰狼","家庭群共同行动。留意肩背灰色被毛和协调的行进。",6,0.75],
	"raven": ["渡鸦","通体近黑，大型尸体旁可聚集多只。",4,0.12],
	"coyote": ["郊狼","比狼纤细，常在开阔草甸单独或成对觅食。",4,0.55],
	"sockeye": ["红鲑","洄游成群时体侧可呈红色。瀑布下与缓流处数量变化最大。",4,0.05],
	"brown_bear": ["棕熊","肩部隆起，夏季可在瀑布争位，秋季更多巡游下游。",9,1.15],
	"bald_eagle": ["白头海雕","成鸟头颈白色，常停在岸树观察水面。",6,0.2],
	"agouti": ["中美刺豚鼠","白天在林下捡拾落果，受惊时窜入浓密植被。",2.5,0.22],
	"howler": ["披肩吼猴","树冠间的深色猴群，清晨吼声能传很远。",4,0.4],
	"ocelot": ["虎猫","黄昏后沿林下小径移动，身上布满链状斑点。",3.5,0.35],
	"jaguar": ["美洲豹","粗壮的斑猫，活动可跨河岸林与湿地。",8,0.9],
	"caiman": ["巴拉圭凯门鳄","贴着水面的轮廓，退水时会聚到尚有水的地点。",5,0.12],
	"jabiru": ["裸颈鹳","高大涉禽，白羽，颈部裸露，常往返巢树与浅塘。",7,0.95],
	"kelp": ["巨藻","从礁石向上伸展的褐色藻柄，海面下形成藻冠。",3.5,0.6],
	"urchin": ["紫海胆","球形壳上竖满棘刺，聚集在岩面或裸露海床。",1.2,0.08],
	"sea_otter": ["南方海獭","仰浮水面进餐，幼崽常留在海面，成体潜到海底捕食。",4,0.25],
	"ringed_seal": ["环斑海豹","冰面或近冰水面的纺锤形身影，育幼依赖雪穴。",5,0.3],
	"polar_bear": ["北极熊","乳白色厚毛，多数时候独行，春季可带幼熊离开产穴。",10,1.2],
	"arctic_fox": ["北极狐","冬季近白、夏季偏褐，往来苔原、鸟崖与海岸。",3,0.28],
	"longnose_bat": ["小长鼻蝠","夜间访花，细长吻部适合探入开放的仙人掌花。",1.8,0.05],
	"cottontail": ["沙漠棉尾兔","灌丛与开阔地交界处的短耳兔，炎热时多在阴凉处休息。",2.2,0.2],
	"cactus_wren": ["仙人掌鹪鹩","在带刺植被中活动，也会取食巨柱仙人掌果实。",2.5,0.12],
	"gila_woodpecker": ["吉拉啄木鸟","在巨柱仙人掌茎侧啄洞，迁出后旧洞可被其他鸟占用。",3,0.15],
	"giraffe": ["马赛长颈鹿","长颈取食树冠嫩梢，疏林中松散结群。",10,1.6],
	"cheetah": ["猎豹","身形细长，开阔地利于观察猎物；追逐失败会损失体力。",7,0.75],
	"warthog": ["普通疣猪","吻部前伸，雌兽常带幼仔；遇险可钻入洞穴。",4,0.45],
	"vulture": ["白背兀鹫","在开阔地上空盘旋，可聚集在同一具尸体旁。",5,0.15],
	"sambar": ["水鹿","有掩护的林地中常见单只或小群，活动与水源相关。",7,0.9],
	"langur": ["灰叶猴","树冠中的叶食者，掉落的枝叶可被下方鹿群利用。",4,0.4],
	"sloth_bear": ["懒熊","偏爱蚁类与果实，可与大型食肉兽共享林地而食物不同。",6,0.85],
	"black_bear": ["亚洲黑熊","林内杂食，秋季觅食对越冬能量储备重要。",7,0.95],
	"sable": ["紫貂","林下与倒木之间的独行小兽，可捕食小型哺乳动物。",2.5,0.18],
	"river_otter": ["欧亚水獭","沿溪流移动，主要利用鱼类。",4,0.28],
	"vole": ["山地田鼠","潮湿草甸中的小型食草动物，冬季可在雪下活动。",1.2,0.06],
	"beaver": ["美洲河狸","缓流与河岸植被交界处活动，可筑坝改变水位。",4,0.35],
	"rainbow_trout": ["虹鳟","在河道中取食水生昆虫、小鱼及暴露的鲑卵。",3.5,0.04],
	"osprey": ["鹗","在开阔水面上空悬停后俯冲抓鱼。",5,0.18],
	"fruit_bat": ["牙买加果蝠","夜间衔走熟果，可把种子带到别处。",2.5,0.08],
	"peccary": ["领西貒","小群穿过林下拱动落叶，寻找落果与昆虫。",4,0.4],
	"marsh_deer": ["沼泽鹿","在浅沼与草洲活动，水位改变可利用地块。",6,0.8],
	"giant_otter": ["巨獭","家庭群沿河段捕鱼，涨水后搜索范围扩大。",5,0.45],
	"pacu": ["帕库鱼","涨水时可游入洪泛林，吞食落水棕榈果。",4,0.06],
	"abalone": ["红鲍","紧贴礁石，截取漂过的藻片。",1.5,0.05],
	"wolf_eel": ["狼鳗","岩洞中守卵，以强颚处理海胆等硬壳猎物。",3,0.15],
	"bearded_seal": ["髯海豹","常在较浅海域的浮冰上休息，春季产仔。",6,0.4],
	"little_auk": ["小海雀","夏季在碎石坡群居繁殖，入海捕食桡足类后回巢喂雏。",2.5,0.1],
	"ptarmigan": ["岩雷鸟","终年留在苔原，积雪时到较早裸露的地面觅食。",3,0.2],
	"whitewing_dove": ["白翅哀鸽","取蜜时传粉，也吃仙人掌果肉。",2.5,0.12],
	"elf_owl": ["姬鸮","可占用啄木鸟留下的仙人掌洞穴，夜捕节肢动物。",2,0.1],
	"harris_hawk": ["栗翅鹰","可与其他成鸟合作育幼并驱赶灌丛中的猎物。",4,0.25],
}
const POOLS = {
	"woodland":["boar","mushroom","pheasant","muntjac","macaque","tit","amur_tiger","amur_leopard","siberian_roe","deer","black_bear","sable","river_otter"],
	"plain":["hare","vetch","butterfly","sparrow","quail","weasel"],
	"steppe":["hare","quail","gazelle","sandgrouse"],
	"highland":["pika","alpine","blue_sheep","yak","snowcock"],
	"arid":["fox","tamarisk","gazelle","jerboa","sandgrouse"],
	"shore":["dragonfly","cattail","egret","frog","crab"],
	"fresh":["mallard","duckweed","teal","crucian","grass_carp","silver_carp"],
	"sea":["gull","anchovy","mackerel","yellow_croaker","tern"]
}
static var meshes := {}
static var material:StandardMaterial3D
static var coat:ShaderMaterial
static var wake:PlaneMesh
static var plumage:QuadMesh

static func prepare_materials() -> void:
	if coat != null: return
	coat = ShaderMaterial.new()
	coat.shader = preload("res://atlas/field_coat.gdshader")
	var views = preload("res://atlas/surfaces/mallard_views.png")
	plumage = QuadMesh.new()
	var feathers := ShaderMaterial.new()
	feathers.shader = preload("res://atlas/mallard_plumage.gdshader")
	feathers.set_shader_parameter("views",views)
	plumage.material = feathers
	wake = PlaneMesh.new()
	wake.size = Vector2(1.65,1.38)
	var ripple := ShaderMaterial.new()
	ripple.shader = preload("res://atlas/waterfowl_ripples.gdshader")
	ripple.set_shader_parameter("views",views)
	wake.material = ripple

static func part(parent:Node3D, key:String, mesh_factory:Callable) -> MeshInstance3D:
	if not meshes.has(key):
		meshes[key] = mesh_factory.call()
	if material == null:
		material = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = .88
	var instance := MeshInstance3D.new()
	instance.mesh = meshes[key]
	instance.material_override = material
	var entry:Array = ENTRIES[key.trim_suffix("_l").trim_suffix("_r")]
	instance.visibility_range_end = clampf(float(entry[2])*50.,28.,360.)
	parent.add_child(instance)
	return instance

static func fox_mesh() -> ArrayMesh:
	var b := Builder.new()
	b.surface.set_uv2(Vector2.ZERO)
	var fur := Color("#a18c73")
	var throat := Color("#dfd2b8")
	var guard := Color("#695f53")
	var ochre := Color("#947252")
	var nose := Color("#282520")
	b.loft([Vector4(-.36,.319,.020,.026),Vector4(-.336,.333,.066,.056),
		Vector4(-.296,.341,.104,.074),Vector4(-.21,.338,.107,.078),
		Vector4(-.119,.345,.090,.075),Vector4(-.027,.346,.098,.080),
		Vector4(.074,.355,.125,.090),Vector4(.138,.366,.130,.085),
		Vector4(.205,.409,.111,.079),Vector4(.246,.444,.075,.066),
		Vector4(.257,.46,.040,.045)],fur,throat,24)
	b.loft([Vector4(.166,.459,.035,.041),Vector4(.188,.478,.066,.070),
		Vector4(.237,.488,.077,.082),Vector4(.272,.496,.072,.084),
		Vector4(.291,.491,.061,.076),Vector4(.315,.479,.051,.061),
		Vector4(.341,.463,.036,.050),Vector4(.369,.448,.027,.036),
		Vector4(.407,.445,.019,.026),Vector4(.423,.445,.013,.021)],fur,throat,24)
	b.ellipsoid(Vector3(.416,.449,0),Vector3(.020,.016,.023),nose,14)
	for s in [-1,1]:
		b.surface.set_uv2(Vector2.ZERO)
		var ear := Vector3(.225,.54,s*.047)
		var a := ear+Vector3(.042,0,s*.022)
		var c := ear+Vector3(-.034,0,s*.016)
		var d := ear+Vector3(.020,0,-s*.024)
		var tip := ear+Vector3(-.012,.092,s*.037)
		b.tri(a,c,tip,guard)
		b.tri(c,d,tip,fur)
		b.tri(d,a,tip,fur)
		b.tri(a.lerp(d,.16)+Vector3.UP*.008,a.lerp(d,.80)+Vector3.UP*.008,tip.lerp(a,.12)+Vector3.RIGHT*.003,Color("#7a624e"))
		var eye := Vector3(.291,.50,s*.071)
		b.ellipsoid(eye,Vector3(.017,.010,.009),guard)
		b.ellipsoid(eye+Vector3(.003,.001,s*.004),Vector3(.010,.009,.009),Color("#6d4a2b"))
		b.ellipsoid(eye+Vector3(.007,.001,s*.008),Vector3(.004,.007,.005),nose)
		b.ellipsoid(eye+Vector3(.009,.004,s*.011),Vector3.ONE*.0019,throat,7)
		b.tube(Vector3(.331,.450,s*.048),Vector3(.418,.437,s*.017),.002,.0015,guard,5)
		for j in 5:
			var wp := Vector3(.352+.004*j,.451+.001*j,s*(.045-.0017*j))
			b.tube(wp,wp+Vector3(-.036-.002*j,.006-.003*j,s*.034),.0006,.0001,throat,4)
		for hind in [true,false]:
			b.surface.set_uv2(Vector2(1. if (s>0)==hind else 2.,.347))
			var pace:float = .032*s
			var hip := Vector3(-.237 if hind else .120,.347,s*.055)
			var knee := hip+Vector3((.063 if hind else -.010)+pace,-.133,s*.004)
			var hock := knee+Vector3(-.077 if hind else -.009,-.115,0)
			var foot := hock+Vector3(.028 if hind else .012,-.081,0)
			b.ellipsoid(hip+Vector3.DOWN*.031,Vector3(.067 if hind else .043,.104,.049),fur)
			b.tube(hip,knee,.060 if hind else .043,.030,fur,12)
			b.ellipsoid(knee,Vector3(.033,.031,.029),ochre)
			b.tube(knee,hock,.031,.016,ochre,12)
			b.ellipsoid(hock,Vector3(.019,.019,.017),ochre)
			b.tube(hock,foot,.019,.014,ochre,10)
			b.ellipsoid(foot+Vector3(.012,-.003,0),Vector3(.035,.017,.024),ochre)
			for j in 3:
				b.ellipsoid(foot+Vector3(.029,-.008,(j-1)*.012),Vector3(.015,.009,.007),guard)
	b.surface.set_uv2(Vector2.ZERO)
	b.loft([Vector4(-.729,.098,.006,.007),Vector4(-.691,.111,.024,.026),
		Vector4(-.624,.135,.043,.047),Vector4(-.557,.165,.054,.056),
		Vector4(-.496,.201,.056,.054),Vector4(-.446,.241,.053,.051),
		Vector4(-.389,.292,.041,.040),Vector4(-.33,.333,.030,.032)],fur,throat,20)
	b.loft([Vector4(-.764,.091,.002,.002),Vector4(-.738,.098,.014,.014),Vector4(-.694,.113,.024,.024)],guard,fur,16)
	return b.finish()

static func mammal(kind:String) -> ArrayMesh:
	var b := Builder.new()
	b.surface.set_uv2(Vector2.ZERO)
	var boar := kind == "boar"
	var pika := kind == "pika"
	var fur := Color("#68544a") if boar else Color("#917e66")
	var light := fur.lightened(.22)
	var dark := fur.darkened(.32)
	# The quadrupeds share a topology, with separate trunk profiles, feet, tails and ears.
	if boar:
		var hide := [Vector4(-.68,.59,.022,.029),Vector4(-.639,.597,.143,.112),
			Vector4(-.552,.613,.218,.155),Vector4(-.431,.64,.247,.184),
			Vector4(-.288,.656,.25,.197),Vector4(-.11,.681,.263,.204),
			Vector4(.046,.690,.290,.212),Vector4(.209,.712,.310,.214),
			Vector4(.311,.726,.296,.197),Vector4(.392,.717,.257,.171),
			Vector4(.502,.682,.209,.148),Vector4(.596,.648,.167,.134),
			Vector4(.685,.611,.139,.116),Vector4(.749,.582,.112,.094),
			Vector4(.825,.544,.080,.071),Vector4(.894,.540,.058,.061)]
		b.loft(hide,Color("#715e4d"),Color("#544942"),28)
		for side in [-1.,1.]:
			for rear in [true,false]:
				var x := -.44 if rear else .288
				var shift:float = .024*side
				var knee := x+(.082 if rear else -.020)+shift
				var ankle := x+(-.079 if rear else .011)+shift
				b.surface.set_uv2(Vector2(1. if (side>0)==rear else 2.,.65))
				b.limb([Vector4(x,.742,.065,.050),Vector4(x,.635,.141,.09),
					Vector4(x+.013,.518,.132,.089),Vector4(knee,.381,.085,.065),
					Vector4(knee,.315,.063,.055),Vector4(ankle,.185,.046,.041),
					Vector4(ankle,.14,.035,.029),Vector4(ankle+.014,.079,.027,.027),
					Vector4(ankle+.036,.042,.033,.024)],side*.128,fur,dark)
				for digit in [-1.,1.]:
					b.ellipsoid(Vector3(ankle+.048,.03,side*.128+digit*.014),
						Vector3(.042,.029,.014),Color("#393431"),12)
			b.surface.set_uv2(Vector2.ZERO)
			var ear := Vector3(.495,.78,side*.103)
			var rim := ear+Vector3(-.084,.16,side*.071)
			var l := ear+Vector3(-.07,.022,side*.024)
			var r := ear+Vector3(.04,.014,side*.025)
			var centre := ear+Vector3(-.041,.065,side*.047)
			b.tri(l,r,centre,Color("#937869"))
			b.tri(l,centre,rim,Color("#7b6254"))
			b.tri(centre,r,rim,Color("#866f5e"))
			b.tri(ear,l,rim,fur)
			b.tri(ear,rim,r,fur)
			var eye := Vector3(.63,.681,side*.122)
			b.ellipsoid(eye,Vector3(.025,.018,.010),dark,12)
			b.ellipsoid(eye+Vector3(.002,.001,side*.006),Vector3(.013,.012,.008),Color("#241e1b"),12)
			b.ellipsoid(eye+Vector3(.006,.005,side*.012),Vector3.ONE*.0022,light,8)
			var tusk := Vector3(.745,.524,side*.077)
			var curve := tusk+Vector3(.028,-.003,side*.025)
			b.tube(tusk,curve,.010,.008,Color("#cbb99a"),10)
			b.tube(curve,curve+Vector3(.003,.038,side*.017),.008,.001,Color("#dfd1b6"),10)
		b.ellipsoid(Vector3(.899,.548,0),Vector3(.030,.055,.067),Color("#695750"),18)
		for side in [-1.,1.]:
			b.ellipsoid(Vector3(.924,.555,side*.026),Vector3(.005,.012,.008),Color("#342b28"),10)
		var tail := Vector3(-.623,.681,0)
		b.tube(tail,Vector3(-.716,.545,.018),.021,.013,fur,10)
		b.tube(Vector3(-.716,.545,.018),Vector3(-.728,.375,.035),.013,.008,dark,10)
		b.ellipsoid(Vector3(-.732,.372,.035),Vector3(.019,.045,.017),dark,12)
		var rng := RandomNumberGenerator.new()
		rng.seed=631
		for j in range(2,9):
			var a:Vector4=hide[j]
			var c:Vector4=hide[j+1]
			for i in 10:
				var section:=a.lerp(c,rng.randf())
				var angle:=rng.randf_range(-.48,.48)
				var base:=Vector3(section.x,section.y+section.z*cos(angle)-.005,sin(angle)*section.w)
				var ridge:=smoothstep(-.6,.07,section.x)*(1.-smoothstep(.25,.43,section.x))
				var tip:=base+Vector3(-rng.randf_range(.025,.049),rng.randf_range(.012,.03)+.024*ridge,0.)
				b.tri(base-Vector3.RIGHT*.007,tip,base+Vector3.RIGHT*.007,dark.lerp(fur,rng.randf()))
	else:
		var s := .55 if pika else 1.
		b.ellipsoid(Vector3(-.038,.16,0)*s,Vector3(.238,.153,.13)*s,fur,16)
		b.ellipsoid(Vector3(.145,.274,0)*s,Vector3(.122,.112,.10)*s,light,14)
		b.ellipsoid(Vector3(.246,.25,0)*s,Vector3(.047,.043,.054)*s,fur)
		for side in [-1,1]:
			var ear := Vector3(.091,.393,side*.052)*s
			var ear_size := Vector3(.037,.052 if pika else .128,.023)*s
			b.ellipsoid(ear,ear_size,fur)
			b.ellipsoid(ear+Vector3(.017,0,0)*s,ear_size*.71,dark)
			b.ellipsoid(Vector3(.203,.296,side*.081)*s,Vector3(.016,.019,.014)*s,Color("#201e18"))
			b.ellipsoid(Vector3(-.12,.111,side*.092)*s,Vector3(.109,.097,.056)*s,fur)
			b.ellipsoid(Vector3(-.059,.032,side*.106)*s,Vector3(.108,.030,.039)*s,light)
			b.ellipsoid(Vector3(.132,.052,side*.062)*s,Vector3(.063,.050,.028)*s,light)
		if not pika: b.ellipsoid(Vector3(-.259,.151,0),Vector3(.056,.048,.043),light)
	return b.finish()

static func leaf(b, foot:Vector3, tip:Vector3, width:float, tint:Color) -> void:
	var mid := foot.lerp(tip,.52)
	var axis := (tip-foot).normalized()
	var across := axis.cross(Vector3.UP)
	if across.length_squared()<.001: across = Vector3.RIGHT
	across = across.normalized()*width
	var ridge := mid+Vector3.UP*width*.24
	b.tri(foot,mid-across,ridge,tint)
	b.tri(mid-across,tip,ridge,tint)
	b.tri(foot,ridge,mid+across,tint.lightened(.07))
	b.tri(mid+across,ridge,tip,tint.lightened(.07))

static func flora(kind:String) -> ArrayMesh:
	var b := Builder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var green := Color("#708052")
	if kind == "mushroom":
		b.tube(Vector3(-.38,.09,-.022),Vector3(.38,.11,.008),.117,.093,Color("#665745"),12)
		for i in 9:
			var p := Vector3(rng.randf_range(-.27,.26),rng.randf_range(.095,.19),rng.randf_range(.04,.09))
			var r := rng.randf_range(.045,.094)
			b.ellipsoid(p,Vector3(r,.021,r*.8),Color("#e1c79b"))
			b.ellipsoid(p+Vector3.UP*.009,Vector3(r*.91,.02,r*.7),Color("#9a7356"))
	elif kind == "duckweed":
		for i in 105:
			var p := Vector3(rng.randfn(0,.07),.009+rng.randf()*.003,rng.randfn(0,.065))
			for j in 3:
				b.ellipsoid(p+Vector3(.005*j,0,.001*j),Vector3(.004,.001,.003),green.lightened(rng.randf()*.22),6)
	elif kind == "cattail":
		for i in 15:
			var p := Vector3(rng.randfn(0,.20),0,rng.randfn(0,.16))
			var tip := p+Vector3(rng.randfn(0,.12),rng.randf_range(.84,1.65),rng.randfn(0,.08))
			b.tube(p,tip,.011,.006,green,6)
			b.tube(tip,tip+Vector3.UP*.19,.023,.019,Color("#604932"),8)
			for j in 4:
				var offset := Vector3(rng.randfn(0,.22),rng.randf_range(.53,1.31),rng.randfn(0,.20))
				leaf(b,p,p+offset,.014,green)
	elif kind == "tamarisk":
		for i in 12:
			var p := Vector3(rng.randfn(0,.17),0,rng.randfn(0,.14))
			var tip := p+Vector3(rng.randfn(0,.38),rng.randf_range(.68,1.32),rng.randfn(0,.36))
			b.tube(p,tip,.023,.007,Color("#765641"))
			for j in 12:
				var foot := p.lerp(tip,rng.randf_range(.25,1.))
				var end := foot+Vector3(rng.randfn(0,.18),rng.randf_range(.05,.31),rng.randfn(0,.18))
				b.tube(foot,end,.009,.002,green,5)
				for k in 6:
					var base := foot.lerp(end,k/6.)
					leaf(b,base,base+Vector3(.03,.045,0).rotated(Vector3.UP,float(k)*2.),.007,green)
	elif kind == "alpine":
		for i in 88:
			var p := Vector3(rng.randfn(0,.081),0,rng.randfn(0,.081))
			p.y = .026+maxf(0.,.09-p.length()*.31)
			b.ellipsoid(p,Vector3(.027,.026,.027),green.darkened(rng.randf()*.22),7)
			if i%3 == 0:
				b.ellipsoid(p+Vector3.UP*.03,Vector3(.009,.006,.009),Color("#ead6ce"),7)
	else:
		for i in 10:
			var p := Vector3(rng.randfn(0,.048),0,rng.randfn(0,.048))
			var tip := p+Vector3(rng.randfn(0,.075),rng.randf_range(.22,.4),rng.randfn(0,.075))
			b.tube(p,tip,.003,.001,green,5)
			for j in 7:
				var foot := p.lerp(tip,(j+1.)/8.)
				for side in [-1,1]:
					leaf(b,foot,foot+Vector3(.045*side,.017,.03),.009,green)
			for j in 4:
				b.ellipsoid(tip+Vector3(.007*j,-.011*j,0),Vector3(.013,.014,.009),Color("#9472aa"))
	return b.finish()

static func mallard() -> ArrayMesh:
	var b := Builder.new()
	b.loft([Vector4(-.27,.092,.016,.008),Vector4(-.17,.073,.084,.087),
		Vector4(-.02,.088,.101,.105),Vector4(.103,.102,.103,.091),
		Vector4(.177,.125,.063,.049)],Color("#807e72"),Color("#bcb5a1"),16)
	b.ellipsoid(Vector3(.105,.127,0),Vector3(.099,.103,.092),Color("#654434"),14)
	b.tube(Vector3(.133,.16,0),Vector3(.139,.224,0),.052,.047,Color("#3f4932"),12)
	b.tube(Vector3(.139,.202,0),Vector3(.141,.216,0),.051,.048,Color("#e1dbbc"),12)
	b.ellipsoid(Vector3(.149,.249,0),Vector3(.074,.063,.061),Color("#355f4d"),16)
	b.ellipsoid(Vector3(.229,.241,0),Vector3(.058,.016,.032),Color("#c0a34a"),12)
	for side in [-1,1]:
		b.ellipsoid(Vector3(.178,.264,.052*side),Vector3(.007,.008,.005),Color("#28271f"))
		b.ellipsoid(Vector3(-.045,.128,.056*side),Vector3(.148,.057,.047),Color("#736e61"),14)
		b.ellipsoid(Vector3(-.096,.128,.089*side),Vector3(.073,.020,.011),Color("#d9d6be"))
		b.ellipsoid(Vector3(-.096,.129,.093*side),Vector3(.059,.017,.010),Color("#4d5679"))
	return b.finish()

static func flier(kind:String, wing:int) -> ArrayMesh:
	var b := Builder.new()
	var gull := kind == "gull"
	var dragon := kind == "dragonfly"
	var dark := Color("#393b34")
	if wing == 0:
		if gull:
			b.ellipsoid(Vector3.ZERO,Vector3(.22,.10,.094),Color("#bfc4c6"),16)
			b.ellipsoid(Vector3(.172,.072,0),Vector3(.095,.075,.074),Color("#dddeda"))
			b.tube(Vector3(.24,.065,0),Vector3(.327,.054,0),.024,.004,Color("#cfac59"))
			for s in [-1,1]:
				b.ellipsoid(Vector3(.217,.091,s*.056),Vector3(.009,.009,.004),dark)
			leaf(b,Vector3(-.17,0,0),Vector3(-.39,.026,0),.075,Color("#b5b9b8"))
		else:
			b.tube(Vector3(-.036,0,0),Vector3(.012,0,0),.0018,.0034,dark,8)
			b.ellipsoid(Vector3(.014,0,0),Vector3(.006,.005,.006),Color("#4f6656"))
			if not dragon:
				for s in [-1,1]:
					b.tube(Vector3(.014,.002,0),Vector3(.023,.011,s*.006),.00065,.0004,dark,4)
	elif gull:
		var tip := Vector3(-.14,.022,.58*wing)
		var elbow := Vector3(.011,.068,.26*wing)
		b.tri(Vector3(.076,0,0),elbow,Vector3(-.15,0,0),Color("#bdc3c7"))
		b.tri(elbow,Vector3(-.18,.027,.31*wing),Vector3(-.15,0,0),Color("#afb6bd"))
		b.tri(elbow,tip,Vector3(-.18,.027,.31*wing),Color("#6c7581"))
		for j in 5:
			leaf(b,elbow.lerp(tip,.12*j),tip+Vector3(-.022*j,.002,-.035*wing*j),.021,Color("#4f555b"))
	elif dragon:
		for j in 2:
			var foot := Vector3(-.007*j,0,0)
			var tip := Vector3(-.018*j,0,wing*.046)
			leaf(b,foot,tip,.0045,Color("#a8b8aa"))
			b.tube(foot,tip,.0008,.0003,Color("#7a8279"),4)
	else:
		for j in 2:
			var foot := Vector3(-.009*j,0,0)
			var tip := Vector3(.024-.043*j,.003,wing*(.033-.007*j))
			leaf(b,foot,tip,.013,Color("#e7e2bc"))
			leaf(b,foot.lerp(tip,.73),tip,.004,dark)
	return b.finish()

static func spawn(parent:Node3D, kind:String, at:Vector3, phase:float) -> Dictionary:
	var body := Node3D.new()
	parent.add_child(body)
	body.position = at
	body.rotation.y = phase
	var animal := {"id":kind,"body":body,"home":at,"phase":phase}
	if kind in ["gull","butterfly","dragonfly"]:
		part(body,kind,flier.bind(kind,0))
		animal.left = part(body,kind+"_l",flier.bind(kind,-1))
		animal.right = part(body,kind+"_r",flier.bind(kind,1))
	elif kind in ["hare","pika","boar","fox"]:
		prepare_materials()
		var hide := part(body,kind,fox_mesh if kind == "fox" else mammal.bind(kind))
		if kind in ["boar","fox"]:
			hide.material_override = coat.duplicate()
			animal.walker = hide
		else:
			hide.material_override = coat
	elif kind == "mallard":
		prepare_materials()
		var hull := part(body,kind,mallard)
		hull.visibility_range_begin = 36.
		var shadow := MeshInstance3D.new()
		shadow.mesh = hull.mesh
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shadow.visibility_range_end = 36.
		body.add_child(shadow)
		var bird := MeshInstance3D.new()
		bird.mesh = plumage
		bird.visibility_range_end = 36.
		bird.extra_cull_margin = .48
		bird.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(bird)
		var rings := MeshInstance3D.new()
		rings.mesh = wake
		rings.position = Vector3(-.08,.028,0.)
		rings.visibility_range_end = 42.
		rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(rings)
	elif Fauna.ANIMALS.has(kind):
		var profile:Dictionary = Fauna.ANIMALS[kind]
		body.scale *= float(profile.scale)
		var hide := part(body,kind,Fauna.mesh.bind(kind))
		if profile.form in ["hoof","bovid","equid","camelid","crawler","primate"]:
			prepare_materials()
			hide.material_override = coat.duplicate()
			animal.walker = hide
		if profile.form == "bird" or kind in ["longnose_bat", "fruit_bat", "elf_owl"]:
			animal.left = part(body,kind+"_l",Fauna.mesh.bind(kind,-1))
			animal.right = part(body,kind+"_r",Fauna.mesh.bind(kind,1))
	else:
		part(body,kind,flora.bind(kind))
	return animal

static func in_season(id:String,term:int) -> bool:
	match id:
		"butterfly": return term>=2 and term<=16
		"vetch","duckweed": return term>=2 and term<=17
		"dragonfly": return term>=6 and term<=16
		"alpine": return term>=5 and term<=17
		"frog": return term>=3 and term<=17
	return true

static func animate(record:Dictionary, time:float, term:int, hour:float, rain:float) -> void:
	if record.get("dead", false):
		if record.get("body", null):
			record.body.visible = false
		return
	var k:String = record.id
	var body:Node3D = record.body
	var home:Vector3 = record.home
	var t:float = time+record.phase
	var individual:float = record.get("member_phase",0.)
	body.visible = in_season(k,term)
	if not body.visible: return
	if record.has("left"):
		var gull := k == "gull"
		var bird := k not in ["butterfly","dragonfly"]
		var over_sea:bool = record.get("biome","")=="sea"
		var nocturnal_flyer := k in ["longnose_bat", "fruit_bat", "elf_owl"]
		var active := gull or over_sea or nocturnal_flyer and (hour<6. or hour>=19.) \
			or (not nocturnal_flyer and hour>=6. and hour<19. and rain<.55)
		var orbit := (2.4 if bird else .17) if active else 0.
		var lift := .13 if bird else .012
		if active: lift = (1.1 if nocturnal_flyer else 2.6) if bird else .52
		var turn := t*(.54 if bird else 1.)
		body.position = home+Vector3(cos(turn)*orbit,lift+sin(t*2.+individual)*orbit*.14,sin(turn)*orbit)
		if active: body.rotation.y = -turn-PI*.5
		var flap := (.19+.32*sin(t*(14. if nocturnal_flyer else 5.)+individual) if bird else .63+.57*sin(t*16.+individual)) if active else (.06 if k=="dragonfly" else 1.15)
		record.left.rotation.x = flap
		record.right.rotation.x = -flap
		if bird:
			record.left.rotation.y = 0. if active else 1.28
			record.right.rotation.y = 0. if active else -1.28
			record.left.scale.z = 1. if active else .47
			record.right.scale.z = record.left.scale.z
	elif k in ["hare","pika"]:
		body.position.y = home.y+maxf(0.,sin(t*3.4+individual))*.052 if fmod(t+individual,8.)<1.7 else home.y
	elif record.has("walker"):
		var nocturnal := k in ["fox","weasel"]
		var active := k=="boar" or (hour<8. or hour>=17. if nocturnal else hour>=6. and hour<19.)
		var travel := t*.30+individual*.12
		var span := .88*body.scale.x if active else 0.
		var facing:float = record.phase
		var offset := Vector3(sin(travel),0,.46*cos(travel)).rotated(Vector3.UP,facing)
		body.position = home+span*offset
		body.rotation.y = facing+atan2(.46*sin(travel),cos(travel)) if active else facing
		# Phase is independent for each animal. Feet take the load on alternating diagonals.
		var speed := .30*span*Vector2(cos(travel),.46*sin(travel)).length()
		var stroke := speed/(3.3*maxf(.01,body.scale.x))
		record.walker.material_override.set_shader_parameter("stride",Vector2(t*3.3+individual,stroke))
	elif k in ["mallard","teal","goose"]:
		var phase:float = record.phase
		var orbit := .19*t
		var span:float = record.get("swim_radius",0.)
		var offset := Vector3(.86*sin(orbit),0,.40*cos(orbit)).rotated(Vector3.UP,phase)
		body.position = home + offset*span + Vector3.UP*sin(t*1.5+individual)*.006
		body.rotation.y = phase+atan2(.40*sin(orbit),.86*cos(orbit)) if span>0. else phase+sin(t*.35)*.20
	elif Fauna.ANIMALS.has(k):
		var form:String = Fauna.ANIMALS[k].form
		if form in ["fish","shrimp"]:
			var turn := t*.48
			# The opaque water surface hides the shoal between brief passes at the surface.
			var rise := sin(t*.93+individual*.25)*.065
			var orbit := .32 if form == "shrimp" else 1.2
			body.position = home+Vector3(cos(turn)*orbit,rise*.45+.018,sin(turn)*orbit*.7)
			body.rotation.y = -atan2(cos(turn)*.7,-sin(turn))+sin(t*8.+individual)*.12
		elif form in ["seal","otter","crocodilian"]:
			var swim := t*.35+individual
			var span := 1.1 if form != "crocodilian" else .65
			body.position = home+Vector3(cos(swim)*span,sin(t*1.2)*.02,sin(swim)*span*.55)
			body.rotation.y = -swim-PI*.5
		elif form == "flora":
			body.rotation.y = record.phase+sin(t*.12)*.05
		else:
			var nocturnal := k in ["ocelot","weasel","jerboa","frog","arctic_fox"]
			var active := (hour<8. or hour>=17.) if nocturnal else (hour>=6. and hour<19.)
			var step := sin(t*.39) if active else 0.
			var pace := .20 if form in ["frog","crab","hopper"] else (.55 if form=="felid" else .72)
			var heading := float(record.phase)
			if form=="crab": heading += PI*.5
			body.position = home+Vector3(cos(heading),0,-sin(heading))*step*pace
			if active and form=="hopper":
				body.position.y += pow(maxf(0.,sin(t*2.8+individual)),2.)*.085*body.scale.y
			body.rotation.z = sin(t*3.+individual)*.048*step
