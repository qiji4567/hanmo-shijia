extends RefCounted

const Almanac = preload("res://atlas/almanac.gd")
const DATA_PATH := "res://atlas/planet_regions.bin"
# Positions are representative label/inspection points in (east longitude, north latitude).
const PLACES := [
	{"name":"亚洲","kind":"大洲","position":Vector2(99,44),"detail":"约 4400 万平方千米（含岛屿）。亚洲与欧洲分属两洲，共享连续的亚欧大陆。"},
	{"name":"欧洲","kind":"大洲","position":Vector2(21,51),"detail":"约 1020 万平方千米，包括亚欧大陆西部及附近岛屿。"},
	{"name":"非洲","kind":"大洲","position":Vector2(22,5),"detail":"约 3000 万平方千米，包括非洲大陆和附近岛屿。"},
	{"name":"北美洲","kind":"大洲","position":Vector2(-104,49),"detail":"约 2400 万平方千米，包含格陵兰岛、加拿大北极群岛等。"},
	{"name":"南美洲","kind":"大洲","position":Vector2(-58,-14),"detail":"约 1780 万平方千米，包括南美大陆及火地岛等岛屿。"},
	{"name":"大洋洲","kind":"大洲","position":Vector2(134,-25),"detail":"约 900 万平方千米，包括澳大利亚大陆及太平洋众多岛屿。"},
	{"name":"南极洲","kind":"大洲","position":Vector2(27,-82),"detail":"约 1400 万平方千米，包括南极大陆及其周围岛屿。"},
	{"name":"太平洋","kind":"大洋","position":Vector2(-151,2),"detail":"位于亚洲、大洋洲与美洲之间。赤道在此跨过国际日期变更线附近海域。"},
	{"name":"大西洋","kind":"大洋","position":Vector2(-30,19),"detail":"位于美洲与欧洲、非洲之间。大西洋中脊沿海盆延伸。"},
	{"name":"印度洋","kind":"大洋","position":Vector2(79,-15),"detail":"亚洲以南、非洲以东、澳大利亚以西的海洋。"},
	{"name":"北冰洋","kind":"大洋","position":Vector2(38,87),"detail":"北极点位于海上，周围是亚欧大陆、北美大陆与格陵兰等岛屿。"},
	{"name":"南大洋","kind":"大洋","position":Vector2(95,-63),"detail":"环绕南极洲，本图以南纬约60°作为与其他大洋的分界。"},
	{"name":"台湾岛","kind":"岛屿","position":Vector2(121,23.6),"detail":"亚洲东缘，西隔台湾海峡与大陆相望，东侧面向太平洋。"},
	{"name":"海南岛","kind":"岛屿","position":Vector2(109.7,19.2),"detail":"南海北部，北隔琼州海峡与雷州半岛相望。"},
	{"name":"本州岛","kind":"岛屿","position":Vector2(138,36),"detail":"日本列岛最大岛屿，岛弧东侧为太平洋。"},
	{"name":"北海道岛","kind":"岛屿","position":Vector2(143,43.5),"detail":"在本州以北，北面为鄂霍次克海。"},
	{"name":"吕宋岛","kind":"岛屿","position":Vector2(121,16),"detail":"菲律宾群岛北部，东临菲律宾海。"},
	{"name":"新几内亚岛","kind":"岛屿","position":Vector2(141,-5),"detail":"澳大利亚以北，隔托雷斯海峡相望，是世界第二大岛。"},
	{"name":"加里曼丹岛","kind":"岛屿","position":Vector2(114,0),"detail":"又称婆罗洲，赤道穿过岛身。"},
	{"name":"苏门答腊岛","kind":"岛屿","position":Vector2(102,-1),"detail":"位于印度洋与马六甲海峡之间，西南岸外侧有俯冲带。"},
	{"name":"爪哇岛","kind":"岛屿","position":Vector2(110,-7.4),"detail":"南临印度洋，岛上的火山带与南面的俯冲带有关。"},
	{"name":"格陵兰岛","kind":"岛屿","position":Vector2(-42,72),"detail":"世界面积最大的岛屿，位于北冰洋与大西洋之间，属北美洲。"},
	{"name":"巴芬岛","kind":"岛屿","position":Vector2(-70,68),"detail":"加拿大北极群岛中最大的岛屿，与格陵兰隔海相望。"},
	{"name":"冰岛","kind":"岛屿","position":Vector2(-19,65),"detail":"位于北大西洋，大西洋中脊在岛上露出海面。"},
	{"name":"大不列颠岛","kind":"岛屿","position":Vector2(-2,54),"detail":"欧洲大陆西北方，隔英吉利海峡与欧洲大陆相望。"},
	{"name":"马达加斯加岛","kind":"岛屿","position":Vector2(47,-19),"detail":"印度洋西部，隔莫桑比克海峡与非洲大陆相望。"},
	{"name":"斯里兰卡岛","kind":"岛屿","position":Vector2(80.7,7.6),"detail":"印度半岛东南侧的热带海岛。"},
	{"name":"古巴岛","kind":"岛屿","position":Vector2(-79.5,22),"detail":"加勒比海北侧，大安的列斯群岛中面积最大的岛屿。"},
	{"name":"夏威夷岛","kind":"岛屿","position":Vector2(-155.55,19.6),"detail":"夏威夷群岛中面积最大的一岛，火山活动与太平洋板块内部热点有关。"},
	{"name":"北岛","kind":"岛屿","position":Vector2(176,-38.6),"detail":"新西兰两大岛之一，隔库克海峡与南岛相望。"},
	{"name":"南岛","kind":"岛屿","position":Vector2(170,-43.5),"detail":"新西兰南岛，南阿尔卑斯山脉沿岛延伸。"},
	{"name":"塔斯马尼亚岛","kind":"岛屿","position":Vector2(146.6,-42),"detail":"隔巴斯海峡与澳大利亚大陆相望。"},
	{"name":"太平洋板块","kind":"板块","position":Vector2(-150,12),"detail":"覆盖太平洋大面积洋底，边缘可见海沟、岛弧与洋中脊。"},
	{"name":"欧亚板块","kind":"板块","position":Vector2(75,54),"detail":"承载欧洲及亚洲大片陆地，其边界也延伸进海底。"},
	{"name":"非洲板块","kind":"板块","position":Vector2(6,15),"detail":"从非洲大陆中西部延伸到相邻洋底。PB2002 单列东侧的索马里板块。"},
	{"name":"北美板块","kind":"板块","position":Vector2(-96,44),"detail":"包括北美大陆大部及附近洋底，东界有大西洋中脊。"},
	{"name":"南美板块","kind":"板块","position":Vector2(-52,-16),"detail":"包括南美大陆大部及东侧洋底，其西缘与纳斯卡板块相接。"},
	{"name":"南极洲板块","kind":"板块","position":Vector2(55,-79),"detail":"包括南极大陆和周围大片海底。"},
	{"name":"印度板块","kind":"板块","position":Vector2(78,19),"detail":"印度板块向北与欧亚板块碰撞，形成喜马拉雅山脉。"},
	{"name":"澳大利亚板块","kind":"板块","position":Vector2(132,-24),"detail":"澳大利亚大陆及部分印度洋洋底所在板块。PB2002 将它和印度板块分列。"},
	{"name":"纳斯卡板块","kind":"板块","position":Vector2(-91,-19),"detail":"向东俯冲到南美板块之下，对应秘鲁—智利海沟和安第斯山脉。"},
	{"name":"菲律宾海板块","kind":"板块","position":Vector2(134,19),"detail":"位于西太平洋，东侧与马里亚纳岛弧、海沟系统相邻。"},
	{"name":"喜马拉雅山脉","kind":"地貌","position":Vector2(86.9,28),"detail":"印度板块与欧亚板块发生大陆碰撞，地壳增厚隆升。"},
	{"name":"安第斯山脉","kind":"地貌","position":Vector2(-69,-22),"detail":"东太平洋洋底在南美洲西缘俯冲，长山链沿大陆边缘延伸。"},
	{"name":"马里亚纳海沟","kind":"地貌","position":Vector2(142.2,11.4),"detail":"太平洋板块向马里亚纳岛弧下方俯冲，岛弧与海沟并列延伸。"},
	{"name":"大西洋中脊","kind":"地貌","position":Vector2(-29.5,36),"detail":"相邻板块在此张开，岩浆冷却形成新的洋壳。"},
	{"name":"江南水乡","kind":"人文","position":Vector2(118.6232711,31.9502610),"detail":"江浦镇外的河渠、稻田、水边村舍和石拱桥。"},
	{"name":"江南长桥","kind":"人文","position":Vector2(118.6217970,31.9409619),"detail":"水乡南面的车马道沿高起的引道上桥，两跨桥面连通河渠两岸。"},
	{"name":"塞伦盖蒂草原","kind":"生境","position":Vector2(34.83,-2.33),"detail":"东非草原。雨季短草原返青，旱季迁徙群移向较湿润处；可观察水牛、角马、斑马、狮与斑鬣狗。"},
	{"name":"卡纳季风林","kind":"生境","position":Vector2(80.65,22.28),"detail":"印度中央邦卡纳。娑罗树林、竹林、草地与水源相连；可观察印度野牛、花鹿、孟加拉虎与豺。"},
	{"name":"东北虎豹林区","kind":"生境","position":Vector2(131.15,43.55),"detail":"吉林与黑龙江交界的针阔混交林。东北虎与东北豹共享部分猎物，食谱占比有别。"},
	{"name":"黄石河谷","kind":"生境","position":Vector2(-110.55,44.60),"detail":"北美黄石北部河谷。开阔草甸、林缘与河岸相连；可观察野牛、马鹿、灰狼与渡鸦。"},
	{"name":"布鲁克斯鲑鱼河","kind":"生境","position":Vector2(-155.85,58.56),"detail":"阿拉斯加布鲁克斯河。红鲑洄游时熊、雕与鸥在瀑布和缓流之间改换位置。"},
	{"name":"巴罗科罗拉多岛","kind":"生境","position":Vector2(-79.85,9.15),"detail":"巴拿马加通湖中的森林岛。树冠猴群、林下刺豚鼠与果蝠共同利用熟果与落果。"},
	{"name":"潘塔纳尔湿地","kind":"生境","position":Vector2(-56.90,-17.00),"detail":"巴西潘塔纳尔。水位决定草洲、林岛与浅塘的连通；可观察水豚、美洲豹、凯门鳄与鹳。"},
	{"name":"蒙特雷藻林","kind":"生境","position":Vector2(-121.90,36.62),"detail":"加州蒙特雷近岸岩礁。巨藻、紫海胆与南方海獭构成藻林恢复的关键链条。"},
	{"name":"斯瓦尔巴峡湾","kind":"生境","position":Vector2(16.05,78.25),"detail":"斯匹次卑尔根附近峡湾与苔原。环斑海豹在海冰雪穴育幼，北极熊在冰面狩猎。"},
	{"name":"萨瓜罗仙人掌林","kind":"生境","position":Vector2(-110.73,32.18),"detail":"亚利桑那索诺兰沙漠。巨柱仙人掌的花、果与旧巢洞在不同时间养活访花者、食果者与洞巢鸟。"},
	{"name":"北美大平原","kind":"生境","position":Vector2(-101.5,43.6),"detail":"北美内陆草地，可在地面观察野牛与叉角羚。"},
	{"name":"澳洲东部疏林","kind":"生境","position":Vector2(148.2,-29.5),"detail":"澳大利亚东部的开阔林地，可在地面观察袋鼠与凤头鹦鹉。"},
	{"name":"撒哈拉沙漠","kind":"生境","position":Vector2(9,25),"detail":"北非的干旱沙地与裸岩，可徒步查看近处的地貌。"},
	{"name":"格陵兰冰原","kind":"生境","position":Vector2(-43,72),"detail":"格陵兰岛内陆，可查看冰原、低温和高纬度的日照。"}
]

var _index: Dictionary
var _cells: PackedByteArray
var _boundaries: Array[PackedVector2Array] = []

func _init() -> void:
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("无法打开全球地理数据")
		return
	if file.get_buffer(4).get_string_from_ascii() != "PGE1":
		push_error("全球地理数据版本无效")
		return
	_index = JSON.parse_string(file.get_pascal_string())
	for segment in file.get_16():
		var count := file.get_16()
		var points := PackedVector2Array()
		points.resize(count)
		var bytes := file.get_buffer(count * 4)
		for point in count:
			points[point] = Vector2(bytes.decode_s16(point * 4), bytes.decode_s16(point * 4 + 2)) / 100.0
		_boundaries.append(points)
	_cells = file.get_buffer(file.get_length() - file.get_position()).decompress(
		int(_index.width) * int(_index.height) * 3, FileAccess.COMPRESSION_DEFLATE)

func boundaries() -> Array[PackedVector2Array]:
	return _boundaries

static func coordinates_text(point: Vector2) -> String:
	var lon := wrapf(point.x, -180.0, 180.0)
	var lat := clampf(point.y, -90.0, 90.0)
	var east_west := "东经" if lon >= 0.0 else "西经"
	var north_south := "北纬" if lat >= 0.0 else "南纬"
	return "%s %.2f°　%s %.2f°" % [east_west, absf(lon), north_south, absf(lat)]

static func daylight_hours(latitude: float, calendar: float) -> float:
	# Geometric sunrise/sunset without atmospheric refraction. Match the scenario's
	# 360-day clock and the solar longitude of 315 degrees at the start of 立春.
	var solar_longitude := fposmod(calendar, Almanac.YEAR_HOURS) * TAU / Almanac.YEAR_HOURS + deg_to_rad(315.0)
	var declination := Almanac.equatorial(solar_longitude, 0.0).y
	var lat := deg_to_rad(clampf(latitude, -89.99999, 89.99999))
	return 24.0 * acos(clampf(-tan(lat) * tan(declination), -1.0, 1.0)) / PI

func describe(point: Vector2, calendar: float) -> Dictionary:
	var lon := wrapf(point.x, -180.0, 180.0)
	var lat := clampf(point.y, -90.0, 90.0)
	var north_south := "赤道" if is_zero_approx(lat) else ("北半球" if lat > 0.0 else "南半球")
	var east_west := "东半球" if lon >= -20.0 and lon < 160.0 else "西半球"
	var zone := "热带" if absf(lat) <= 23.44 else ("温带" if absf(lat) < 66.56 else "寒带")
	var result := {
		"region":"地理资料缺失", "plate":"未知板块", "island":"", "land":false,
		"hemisphere":north_south + " · " + east_west, "climate":zone,
		"daylight_hours":daylight_hours(lat, calendar), "coordinates":coordinates_text(point)
	}
	if _cells.is_empty():
		return result
	var width := int(_index.width)
	var height := int(_index.height)
	var x := clampi(floori((lon + 180.0) * width / 360.0), 0, width - 1)
	var y := clampi(floori((90.0 - lat) * height / 180.0), 0, height - 1)
	var cell := (y * width + x) * 3
	var region_id := _cells[cell]
	result.land = region_id > 0 and region_id <= int(_index.land_count)
	result.plate = _index.plates[_cells[cell + 1]]
	result.island = _index.islands[_cells[cell + 2]]
	result.region = _index.regions[region_id]
	if result.island != "":
		result.region += " · " + str(result.island)
	return result
