extends RefCounted

enum Rank { VILLAGE, TOWNSHIP, TOWN, COUNTY, COMMANDERY, PROVINCE, CAPITAL }
const LABELS = ["村落", "乡", "市镇", "县城", "郡府", "州治", "京城"]
const LANDMARKS = ["村舍", "乡舍", "商栈", "县廷", "郡署", "州署", "宫城正殿"]

# Game hierarchy. The first thirty-three places keep their original order so
# saved visit indices stay valid. Later rows fill in the Han provinces,
# commanderies and counties that a country of this size actually administered.
const CITIES = [
	["洛阳",112.45,34.62,Rank.CAPITAL], ["长安",108.94,34.26,Rank.PROVINCE],
	["成都",104.07,30.67,Rank.PROVINCE], ["建业",118.8,32.06,Rank.COMMANDERY],
	["襄阳",112.14,32.05,Rank.PROVINCE], ["邺",114.4,36.1,Rank.PROVINCE],
	["辽东",123.2,41.3,Rank.COMMANDERY], ["交趾",105.96,21.13,Rank.COMMANDERY],
	["武威",102.64,37.93,Rank.COMMANDERY], ["许县",113.83,34.02,Rank.COUNTY],
	["江陵",112.19,30.35,Rank.COMMANDERY], ["汉中",107.03,33.07,Rank.COMMANDERY],
	["下邳",117.91,34.12,Rank.COUNTY], ["寿春",116.78,32.58,Rank.PROVINCE],
	["晋阳",112.43,37.72,Rank.PROVINCE], ["蓟",116.35,39.89,Rank.PROVINCE],
	["临淄",118.31,36.82,Rank.PROVINCE], ["会稽",120.58,30.,Rank.COMMANDERY],
	["长沙",112.98,28.20,Rank.COMMANDERY], ["南海",113.27,23.13,Rank.COMMANDERY],
	["永昌",99.17,25.12,Rank.COMMANDERY], ["敦煌",94.66,40.14,Rank.COMMANDERY],
	["武都",104.92,33.40,Rank.COMMANDERY], ["梓潼",105.16,31.64,Rank.COUNTY],
	["柳溪村",112.29,34.57,Rank.VILLAGE], ["桑田乡",112.67,34.54,Rank.TOWNSHIP],
	["河津镇",112.65,34.80,Rank.TOWN], ["竹里村",103.94,30.76,Rank.VILLAGE],
	["锦水乡",104.26,30.54,Rank.TOWNSHIP], ["江浦镇",118.62,31.95,Rank.TOWN],
	["嵩山寨",112.95,34.48,Rank.VILLAGE], ["太白寨",107.75,34.05,Rank.VILLAGE],
	["青城寨",103.55,30.90,Rank.VILLAGE],
	# Remaining province seats.
	["谯",115.78,33.87,Rank.PROVINCE], ["鄄城",115.51,35.56,Rank.PROVINCE],
	["郯",118.35,34.61,Rank.PROVINCE], ["陇县",106.86,34.91,Rank.PROVINCE],
	["广信",111.30,23.52,Rank.PROVINCE],
	# Commanderies of Sili, Yu, Ji, Yan, Xu and Qing.
	["怀县",113.07,35.09,Rank.COMMANDERY], ["安邑",111.22,35.14,Rank.COMMANDERY],
	["弘农",110.88,34.52,Rank.COMMANDERY], ["高陵",109.07,34.53,Rank.COMMANDERY],
	["槐里",108.61,34.27,Rank.COMMANDERY], ["阳翟",113.47,34.16,Rank.COMMANDERY],
	["平舆",114.62,32.96,Rank.COMMANDERY], ["睢阳",115.65,34.41,Rank.COMMANDERY],
	["相县",116.77,33.96,Rank.COMMANDERY], ["陈县",114.88,33.73,Rank.COMMANDERY],
	["鲁县",116.99,35.60,Rank.COMMANDERY], ["巨鹿",115.03,37.22,Rank.COMMANDERY],
	["常山",114.57,38.15,Rank.COMMANDERY], ["中山",114.99,38.52,Rank.COMMANDERY],
	["安平",115.52,38.23,Rank.COMMANDERY], ["河间",116.10,38.45,Rank.COMMANDERY],
	["清河",115.67,37.07,Rank.COMMANDERY], ["邯郸",114.49,36.61,Rank.COMMANDERY],
	["南皮",116.71,38.04,Rank.COMMANDERY], ["陈留",114.35,34.79,Rank.COMMANDERY],
	["濮阳",115.03,35.70,Rank.COMMANDERY], ["奉高",117.13,36.20,Rank.COMMANDERY],
	["昌邑",116.28,35.07,Rank.COMMANDERY], ["定陶",115.57,35.07,Rank.COMMANDERY],
	["无盐",116.47,35.91,Rank.COMMANDERY], ["济宁",116.59,35.41,Rank.COMMANDERY],
	["卢县",116.75,36.25,Rank.COMMANDERY], ["开阳",118.35,35.25,Rank.COMMANDERY],
	["彭城",117.18,34.26,Rank.COMMANDERY], ["广陵",119.43,32.39,Rank.COMMANDERY],
	["东平陵",117.25,36.75,Rank.COMMANDERY], ["平原",116.43,37.16,Rank.COMMANDERY],
	["临济",118.05,37.15,Rank.COMMANDERY], ["剧县",118.80,36.70,Rank.COMMANDERY],
	["黄县",120.53,37.65,Rank.COMMANDERY],
	# Commanderies of Jing, Yang, Yi, Liang, Bing, You and Jiao.
	["宛县",112.53,33.00,Rank.COMMANDERY], ["安陆",113.69,31.26,Rank.COMMANDERY],
	["泉陵",111.61,26.22,Rank.COMMANDERY], ["郴县",113.03,25.79,Rank.COMMANDERY],
	["临沅",111.69,29.03,Rank.COMMANDERY], ["宛陵",118.76,30.95,Rank.COMMANDERY],
	["南昌",115.90,28.68,Rank.COMMANDERY], ["吴县",120.62,31.30,Rank.COMMANDERY],
	["舒县",117.02,31.25,Rank.COMMANDERY], ["江州",106.48,29.62,Rank.COMMANDERY],
	["雒县",104.28,31.13,Rank.COMMANDERY], ["武阳",103.82,30.20,Rank.COMMANDERY],
	["且兰",107.52,26.58,Rank.COMMANDERY], ["邛都",102.26,27.89,Rank.COMMANDERY],
	["滇池",102.70,24.88,Rank.COMMANDERY], ["狄道",103.86,35.38,Rank.COMMANDERY],
	["冀县",105.73,34.75,Rank.COMMANDERY], ["允吾",102.85,36.34,Rank.COMMANDERY],
	["临泾",107.37,35.68,Rank.COMMANDERY], ["富平",106.20,37.99,Rank.COMMANDERY],
	["觻得",100.45,38.93,Rank.COMMANDERY], ["禄福",98.51,39.74,Rank.COMMANDERY],
	["长子",112.88,36.12,Rank.COMMANDERY], ["肤施",109.73,38.29,Rank.COMMANDERY],
	["离石",111.13,37.52,Rank.COMMANDERY], ["九原",109.80,40.66,Rank.COMMANDERY],
	["云中",111.67,40.57,Rank.COMMANDERY], ["成乐",111.90,40.38,Rank.COMMANDERY],
	["阴馆",112.70,39.15,Rank.COMMANDERY], ["临戎",106.80,40.40,Rank.COMMANDERY],
	["涿县",115.97,39.49,Rank.COMMANDERY], ["高柳",113.60,40.08,Rank.COMMANDERY],
	["沮阳",115.97,40.45,Rank.COMMANDERY], ["渔阳",116.84,40.38,Rank.COMMANDERY],
	["土垠",118.10,39.83,Rank.COMMANDERY], ["阳乐",119.60,41.10,Rank.COMMANDERY],
	["高句骊",125.35,41.12,Rank.COMMANDERY], ["朝鲜",125.75,39.03,Rank.COMMANDERY],
	["布山",109.92,23.12,Rank.COMMANDERY], ["合浦",109.20,21.66,Rank.COMMANDERY],
	["胥浦",105.72,19.81,Rank.COMMANDERY], ["西卷",107.08,16.74,Rank.COMMANDERY],
	# Counties under the larger commanderies.
	["新郑",113.74,34.40,Rank.COUNTY], ["长社",113.85,34.22,Rank.COUNTY],
	["鄢陵",114.18,34.10,Rank.COUNTY], ["昆阳",113.35,33.74,Rank.COUNTY],
	["平阳",111.52,36.08,Rank.COUNTY], ["蒲坂",110.45,34.87,Rank.COUNTY],
	["陕县",111.20,34.72,Rank.COUNTY], ["渑池",111.76,34.77,Rank.COUNTY],
	["陈仓",107.39,34.36,Rank.COUNTY], ["新野",112.36,32.52,Rank.COUNTY],
	["鲁阳",112.85,33.74,Rank.COUNTY], ["叶县",113.36,33.62,Rank.COUNTY],
	["柴桑",115.94,29.69,Rank.COUNTY], ["鄱阳",116.70,29.00,Rank.COUNTY],
	["阆中",106.00,31.56,Rank.COUNTY], ["垫江",106.25,30.00,Rank.COUNTY],
	["揟次",103.05,37.62,Rank.COUNTY], ["中宿",113.22,23.72,Rank.COUNTY],
	["四会",112.73,23.34,Rank.COUNTY], ["新息",114.88,32.74,Rank.COUNTY],
	["召陵",114.18,33.57,Rank.COUNTY], ["阳城",113.18,34.40,Rank.COUNTY],
	["解县",110.83,34.95,Rank.COUNTY], ["池阳",108.84,34.53,Rank.COUNTY],
	["雍县",107.40,34.52,Rank.COUNTY], ["竟陵",113.10,30.65,Rank.COUNTY],
	["西陵",114.87,30.70,Rank.COUNTY], ["芜湖",118.38,31.33,Rank.COUNTY],
	["湖熟",118.98,31.86,Rank.COUNTY], ["钱唐",120.16,30.25,Rank.COUNTY],
	["余暨",120.30,30.08,Rank.COUNTY], ["涪县",104.68,31.47,Rank.COUNTY],
	["僰道",104.62,28.73,Rank.COUNTY], ["谷昌",102.86,25.04,Rank.COUNTY],
	["勇士",104.15,36.05,Rank.COUNTY], ["鹯阴",104.68,36.55,Rank.COUNTY],
	["圜阴",110.12,37.96,Rank.COUNTY], ["阳邑",112.68,37.42,Rank.COUNTY],
	["良乡",116.14,39.74,Rank.COUNTY], ["安市",122.85,40.88,Rank.COUNTY],
	["龙编",106.18,21.28,Rank.COUNTY], ["徐闻",110.18,20.33,Rank.COUNTY]
]

static func fortified(place_name:String) -> bool:
	return place_name.ends_with("寨")

# 0 中原，1 江南岭南湿润，2 北边与河西干旱。只改屋面出檐和墙色，不改街巷坐标。
static func climate_belt_at(lon:float, lat:float) -> int:
	if lat < 31.2:
		return 1
	if lat > 38.6 or lon < 101.5:
		return 2
	return 0

static func climate_belt(place_name:String) -> int:
	for place in CITIES:
		if place[0] == place_name:
			return climate_belt_at(float(place[1]), float(place[2]))
	return 0

static func tier(place_name:String)->int:
	for place in CITIES:
		if place[0] == place_name:
			return place[3]
	return Rank.COUNTY

static func display_name(place_name:String)->String:
	if fortified(place_name):
		return "山寨 · %s" % place_name
	return "%s · %s" % [LABELS[tier(place_name)],place_name]
