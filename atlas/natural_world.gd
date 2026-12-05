extends RefCounted

# Natural Earth's public-domain 1:50m rivers, registered to coasts_and_rivers.png.
# Each mask pixel takes the nearest centreline within two pixels, including
# tributaries (zero). Only a river/bank pixel of the finer hydrography can use
# its name. Lake polygons and the open ocean keep their own identities.
# Source: https://www.naturalearthdata.com/downloads/50m-physical-vectors/50m-rivers-lake-centerlines/
const RIVER_NAMES = preload("res://atlas/major_rivers.png")
static var _river_names: Image

# The bounds select Qinghai Lake's polygon from the regional lake raster.
# Its tributaries and the neighbouring saline basins have separate habitats.
static func is_qinghai_lake(position: Vector2, hydro: Color) -> bool:
	var lonlat := Vector2(103.0 + position.x / 2.8, 34.0 - position.y / 2.4)
	return hydro.b > .1 and Rect2(99.55, 36.50, 1.35, .80).has_point(lonlat)

# These sites are atlas positions. Both channel points coincide with a fully
# covered river pixel on the same hydrography used by the local landscape.
static func sites() -> Array[Dictionary]:
	return [
		{"title":"黄河 · 晋陕峡谷", "position":Vector2(20.9, -5.1), "river":"黄河"},
		{"title":"长江 · 荆江", "position":Vector2(25.9, 8.9), "river":"长江"},
		{"title":"阴山以北 · 草原", "position":Vector2(33.6, -24.0)},
		{"title":"唐古拉山 · 高寒山地", "position":Vector2(-31.1, 2.7)},
		{"title":"塔里木盆地 · 沙地", "position":Vector2(-54.6, -11.3)},
		{"title":"青海湖 · 湖面", "position":Vector2(-7.6, -6.9)},
	]

# The Eastern Han course of the lower Yellow River differs from the modern base map.
# Historical geography: https://www.resci.cn/CN/abstract/article/1007-7588/46935
static func guide() -> Array[Dictionary]:
	return [
		{"title":"谷底、河漫滩与阶地", "text":"山溪下切，谷底渐深。河流进入平缓地带，在河槽两旁留下低平的河漫滩，丰水时可能再度漫上。河床继续下切以后，旧滩便可能成为高出河面的阶地。同一条河两旁的田舍，高出河槽多少，会影响涨水时先淹到哪里。"},
		{"title":"平原、盆地与高原", "text":"看地貌需要同时看高程和周围的起伏。平原可以由泥沙长期堆积形成；盆地四周较高，水和泥沙容易向低处汇集；高原也有平坦的地面，却整体处在较高海拔。打开「地貌与灾情」可看当前地点东西两侧的地势剖面。"},
		{"title":"飞蝗与田间虫害", "text":"河湖水位退落，露出的滩地会改变飞蝗的栖息环境。蝗群迁飞时，受害范围可以跨越田界。另一些虫害在一片田里逐渐加重，先见禾叶受损，随后才影响收成。在村中记事可查看实际损失。"},
		{"title":"震动与滑坡", "text":"地下断层突然错动，释放的能量以地震波传播。地震可以发生在平地，也可使陡坡上的松散土石滑落。连日降雨时，渗入坡体的水也会降低边坡稳定性。山地的一处滑坡，有时能把坡脚通往谷外的路掩住。"},
		{"title":"陆地从哪里来", "text":"陆地是地球表面没有被海洋长期覆盖的部分。山脉、盆地、平原和岛屿都可以是陆地。大陆地壳由岩浆冷却、古老岩块拼合等过程逐渐长成。板块挤压能把岩层抬起。海面下降也能让原来淹没的地面露出来。河流也能在岸边造陆。河口年年积下泥沙，滩地淤高，岸线就可能向海伸展。"},
		{"title":"一层土里的天地", "text":"脚下的土地可以是岩壁、沙滩，也可以覆着土壤。岩石经风化裂解，砂粒、粉粒和黏粒同腐烂的草叶、根须混合。孔隙里存着水和空气，虫与微生物也在其中生活。因而露出水面的新滩要经过很长时间才会长成耕土。"},
		{"title":"沙子走过的路", "text":"岩石碎裂，颗粒被水或风带走，一路碰撞、磨蚀。急水能推动砾石，流速一慢，沙粒先于细泥落下。河湾内侧可以长出沙洲。沙地上，风把沙粒推过坡顶，在背风坡堆起沙丘。"},
		{"title":"山川与分水岭", "text":"岩层抬升成山，雨雪和溪流又把坡面切成沟谷。一道山脊的两边，水会向不同山谷流去。雨水沿着各条支流，最后来到同一处出口。向这个出口汇水的全部区域，就是它上游的流域。"},
		{"title":"水滴、云与雨滴", "text":"阳光使水面和湿土里的水蒸发，草木也向空气放出水汽。湿空气上升冷却，水汽在微粒上凝成细小水滴，聚在一起成为云。云滴碰并长大，或云中冰晶下落融化，就成了落地的雨滴。草叶遇冷时，附近的水汽也能直接凝成露珠。"},
		{"title":"雪花、雪片与雪地", "text":"寒云里，水汽在冰晶上凝华。冰的晶格让雪花常呈六角形，有的长成枝状，有的像针或薄板。冰晶可以单独落下，也可彼此黏连成较大的雪片。地面足够冷，落雪越积越厚就成了雪地。回暖后融水渗土或汇入溪沟。"},
		{"title":"泉水怎样汇成河", "text":"雨水和融雪一部分沿坡面流下，一部分渗进土层和岩隙。地下水在坡脚出露就形成泉。细沟汇成溪流，支流汇入干流，河水由此接续。一次降雨停了，泉水和土层仍能慢慢向溪河补水。"},
		{"title":"溪流与瀑布", "text":"溪水顺着谷底的坡降向下流。河床若突然出现岩坎，水会离开岩面跌落，形成瀑布，溅起的细水滴和卷入的空气让跌水发白。跌水冲刷坎下的岩屑，历久能磨出深潭。"},
		{"title":"湖泊、湿地与海", "text":"水流进入洼地，来水超过蒸发、渗漏和外流时，便能积成湖泊。浅岸常发育湿地，芦根能拦住细泥。许多河流最终入海，也有河流止于内陆湖盆。蒸发又把水送回天空。"},
		{"title":"草原为何开阔", "text":"在半干旱地带，雨水能养活耐旱的草，却难以维持连片密林。草根在土里织成网，减缓风蚀和水土流失。雨季草叶抽长，寒旱时地上枯黄，许多草仍靠地下的根和芽熬到来年。"},
		{"title":"黄河与泥沙", "text":"黄河发源于青藏高原，北折绕过河套，南下穿行晋陕峡谷，再转向东方。中游的许多支流切过黄土沟壑，把细泥带入干流。下游坡缓，泥沙沉积，河床变化，泛滥时河水可能另辟去路。东汉王景治河以后，下游沿东汉故道行水。舆图水线取自现代地理资料。"},
		{"title":"长江与江湖", "text":"长江源出青藏高原。上游干流先后流经通天河、金沙江河段，汇集群山来水，再穿三峡出山。到荆江，坡势转缓，江道曲折。沿途支流带来新的水和泥沙，相通的湖泊还能在汛期蓄水。江水最终向东入海。"},
	]

static func river_at(position: Vector2, hydro: Color) -> String:
	if hydro.g <= .36 or hydro.r < .5 or hydro.b > .25:
		return ""
	if not _river_names:
		_river_names = RIVER_NAMES.get_image()
	var size := _river_names.get_size() - Vector2i.ONE
	var uv := (position + Vector2(84, 48)) / Vector2(168, 96)
	if not Rect2(Vector2.ZERO, Vector2.ONE).has_point(uv):
		return ""
	var pixel := Vector2i((uv * Vector2(size)).round())
	var code := roundi(_river_names.get_pixelv(pixel).r * 255.)
	match code:
		255: return "黄河"
		127: return "长江"
	return ""

static func weather_entries(weather: Dictionary, over_water: bool) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	match int(weather.get("kind", 0)):
		4:
			var snow_text := "云中的水汽在冰晶上凝华，细小雪花正在落下。"
			if float(weather.get("snow_aggregate", 0.)) >= .5:
				snow_text += "气温接近融点，冰晶容易黏成较大的雪片。"
			entries.append({"title":"落雪", "text":snow_text})
		2:
			var rain_text := "雨滴落到水面，降水直接补入这片水域。" if over_water else "雨滴落到地面，一部分渗入土里。地表来不及吸收的水沿低处流走。"
			entries.append({"title":"雨滴", "text":rain_text})
		3:
			entries.append({"title":"雾", "text":"近地面的空气潮湿，细小水滴悬浮在眼前，远处的轮廓变淡。"})
		1:
			entries.append({"title":"云", "text":"头顶有云。湿空气冷却后，许多细小水滴或冰晶悬在高空，把日光散向四周。"})
	if over_water:
		return entries
	var snowpack := float(weather.get("snow", 0.))
	if snowpack > .10:
		var melting := float(weather.get("temp", 0.)) > .5
		var pack_text := "先前落下的雪还覆盖着地表。"
		pack_text += "眼下气温已回升，融水逐渐润湿表土，坡面上的水向低处汇集。" if melting else "低温让积雪得以保留，雪层中的空气减缓了地表热量散失。"
		entries.append({"title":"雪地消融" if melting else "雪地", "text":pack_text})
	if float(weather.get("dew", 0.)) > .12:
		entries.append({"title":"露水", "text":"风弱、近地面潮湿，冷却的表面能让水汽凝成小水滴。草叶、石面上都可能结露。"})
	if snowpack <= .10 and int(weather.get("kind", 0)) != 2 and float(weather.get("wetness", 0.)) > .38:
		entries.append({"title":"地表仍湿", "text":"地表还留有水分，水能从湿土中慢慢下渗，也能在日照和风的作用下重新蒸发。"})
	return entries

static func observe(land, map_position: Vector2, weather: Dictionary) -> Dictionary:
	var local: Vector2 = land.from_map(map_position)
	var habitat: String = land.habitat_at(local.x, local.y)
	var altitude: float = land.base_height(map_position)
	var hydro: Color = land.hydro_at(map_position, altitude)
	var entries: Array[Dictionary] = []
	var title := ""
	var river := ""
	match habitat:
		"water", "shore":
			var bank := habitat == "shore"
			river = river_at(map_position, hydro)
			if hydro.r < .5 or (bank and hydro.r < .9):
				title = "海岸" if bank else "海面"
				entries.append({"title":"海陆交界" if bank else "海水", "text":"浪和沿岸水流搬运沙粒。海岸可随侵蚀后退，也可因沉积而向海伸展。" if bank else "这里是与大海相连的水面。海水受热蒸发，水汽随风移向别处，盐分多留在海中。"})
			elif hydro.b > .1:
				title = "湖岸" if bank else "湖面"
				entries.append({"title":"湖盆积水", "text":"水在低洼处汇聚成湖。岸边水浅、流速小，细泥容易沉下。雨水、地下水和入湖河流都能补给湖水。"})
				if is_qinghai_lake(map_position, hydro):
					entries.append({"title":"青海湖裸鲤", "text":"青海湖的湖水含盐。裸鲤平时在湖里生长，春夏间，成熟的鱼在河口集结，再溯入淡水支流产卵。"})
			else:
				title = ("河岸" if bank else "河面") if river.is_empty() else (river + (" · 河岸" if bank else " · 河面"))
				entries.append({"title":"河岸沉积" if bank else "河水", "text":"流水带来的砂砾会在流速减慢处沉积。内湾能长出沙滩，外湾岸脚却常受冲刷。" if bank else "这里落在河道上。上游的径流汇入河槽，水沿河床向下游搬运泥沙。"})
				if river == "黄河":
					entries.append({"title":"黄河水系", "text":"黄河中游的支流将黄土沟壑中的细泥送入干流。水能带走多少泥沙，取决于来水和沿途河床。"})
				elif river == "长江":
					entries.append({"title":"长江水系", "text":"金沙江来水穿过峡谷，东下时又有众多支流加入。平原河段弯曲，江水与相通的湖泊可以互相补给。"})
		"steppe":
			title = "草原"
			entries.append({"title":"草原的土层", "text":"眼前是开阔的草地。耐旱的草把细根铺进土层，雨来时吸水，风起时也能抓住沙土。"})
		"arid":
			title = "干旱地表"
			entries.append({"title":"风与沙子", "text":"这里地表干燥，植被稀疏。风能推动松散的沙粒沿地面跳跃，遇阻或减弱时，沙粒便会落下堆积。"})
		"highland":
			title = "高寒山地"
			entries.append({"title":"裸岩与碎石", "text":"高处冷，植被逐渐稀疏。渗进岩缝的水反复冻融，可使岩块破裂。碎石崩下山坡，再由溪流搬走。"})
		"woodland":
			title = "林地"
			entries.append({"title":"林下土壤", "text":"树冠承接雨滴，落叶覆盖地面。叶片和枯根在土中分解，有机质同风化的矿物颗粒混合，根系也给下渗的水留下通道。"})
		_:
			title = "田野"
			entries.append({"title":"脚下的土地", "text":"这片陆地上，矿物颗粒、有机质、水和空气共同构成根须生长的土层。大雨时，裸露的表土容易随径流迁移。"})
	entries.append_array(weather_entries(weather, habitat == "water"))
	return {"title":title, "entries":entries, "river":river}
