extends RefCounted

enum Rank { VILLAGE, TOWNSHIP, TOWN, COUNTY, COMMANDERY, PROVINCE, CAPITAL }
const LABELS = ["村落", "乡", "市镇", "县城", "郡府", "州治", "京城"]
const LANDMARKS = ["村舍", "乡舍", "商栈", "县廷", "郡署", "州署", "宫城正殿"]

# Game hierarchy. The small settlements are fictional sites placed near regional centres.
const CITIES = [
	["洛阳",112.45,34.62,Rank.CAPITAL], ["长安",108.94,34.26,Rank.PROVINCE],
	["成都",104.07,30.67,Rank.PROVINCE], ["建业",118.8,32.06,Rank.COMMANDERY],
	["襄阳",112.14,32.05,Rank.PROVINCE], ["邺",114.4,36.1,Rank.PROVINCE],
	["辽东",123.2,41.3,Rank.COMMANDERY], ["交趾",105.96,21.13,Rank.COMMANDERY],
	["武威",102.64,37.93,Rank.COMMANDERY], ["许县",113.83,34.02,Rank.COUNTY],
	["江陵",112.19,30.35,Rank.COMMANDERY], ["汉中",107.03,33.07,Rank.COMMANDERY],
	["下邳",117.91,34.12,Rank.COUNTY], ["寿春",116.78,32.58,Rank.PROVINCE],
	["晋阳",112.43,37.72,Rank.PROVINCE], ["蓟",116.35,39.89,Rank.PROVINCE],
	["临淄",118.31,36.82,Rank.COUNTY], ["会稽",120.58,30.,Rank.COMMANDERY],
	["长沙",112.98,28.20,Rank.COMMANDERY], ["南海",113.27,23.13,Rank.COMMANDERY],
	["永昌",99.17,25.12,Rank.COMMANDERY], ["敦煌",94.66,40.14,Rank.COMMANDERY],
	["武都",104.92,33.40,Rank.COMMANDERY], ["梓潼",105.16,31.64,Rank.COUNTY],
	["柳溪村",112.29,34.57,Rank.VILLAGE], ["桑田乡",112.67,34.54,Rank.TOWNSHIP],
	["河津镇",112.69,34.82,Rank.TOWN], ["竹里村",103.94,30.76,Rank.VILLAGE],
	["锦水乡",104.26,30.54,Rank.TOWNSHIP], ["江浦镇",118.62,31.95,Rank.TOWN]
]

static func tier(place_name:String)->int:
	for place in CITIES:
		if place[0] == place_name:
			return place[3]
	return Rank.COUNTY

static func display_name(place_name:String)->String:
	return "%s · %s" % [LABELS[tier(place_name)],place_name]
