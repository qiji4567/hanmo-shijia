extends RefCounted
## Small-scale fishing grounds off the Kuaiji coast. Vessel capacity and prices are game units.
## Modern habitat reference: 宁波市（象山）海洋生态保护修复工程项目海域使用论证报告书.
## https://zjjcmspublic.oss-cn-hangzhou-zwynet-d01-a.internet.cloud.zj.gov.cn/jcms_files/jcms1/web3507/site/attach/0/e359e82ecffd4a04858a174c1379571d.pdf

const GROUNDS := {
	"flat": {"name": "潮沟泥滩", "note": "细水从一道道沟里淌过，泥面上散着蛏眼和蟹洞。"},
	"bay": {"name": "内湾", "note": "两岬之间风浪较小，成群的小鱼常沿着湾岸转向。"},
	"reef": {"name": "岛边礁场", "note": "礁石间夹着深浅不一的水槽，缝里藏着螺、蟹和章鱼。"},
	"offshore": {"name": "外海渔场", "note": "出了岛口水深浪长，渔人循着水色和盘旋的海鸟找鱼群。"},
}

const BOATS := {
	"raft": {
		"name": "赶海竹筏", "grounds": ["flat"], "gear": "徒手采拾", "capacity": 2,
		"note": "筏底平，能拖上泥滩，筏上的两只浅篓用来装贝。"
	},
	"skiff": {
		"name": "浅底划子", "grounds": ["flat", "bay"], "gear": "抄网", "capacity": 2,
		"note": "一支短桨转得过窄沟，坐在低舷边就能伸网抄虾。"
	},
	"netboat": {
		"name": "撒网小舟", "grounds": ["bay"], "gear": "撒网", "capacity": 3,
		"note": "船头空出一块踏板，撒网人站在这里能把圆网抛开。"
	},
	"lobsterboat": {
		"name": "放笼船", "grounds": ["bay", "reef"], "gear": "竹笼", "capacity": 3,
		"note": "宽船腹叠得下竹笼，笼绳盘在舷内，方便顺着礁边收放。"
	},
	"sailboat": {
		"name": "单帆钓船", "grounds": ["reef", "offshore"], "gear": "钓线", "capacity": 3,
		"note": "借一面帆驶出岛口，收帆后沿舷放线，钓礁鱼和掠过船边的大鱼。"
	},
	"seineboat": {
		"name": "合伙围网船", "grounds": ["bay", "offshore"], "gear": "围网", "capacity": 5,
		"note": "几户合撑一条宽船，网和筐占满中舱，遇上鱼群得合力收网。"
	},
}

# Empty gears mark organisms that the household only observes. Signs describe what the crew can see or hear.
const SPECIES := {
	"razor_clam": {"name": "缢蛏", "grounds": ["flat"], "gears": ["徒手采拾"], "value": 2,
		"sign": "一双小孔并排留在软泥上，轻踩旁边的泥，两股细水便冒了出来。"},
	"mud_cockle": {"name": "泥蚶", "grounds": ["flat"], "gears": ["徒手采拾"], "value": 2,
		"sign": "一枚厚壳半露在泥里，壳面鼓起一条条粗棱。"},
	"littleneck": {"name": "花蛤", "grounds": ["flat"], "gears": ["徒手采拾"], "value": 1,
		"sign": "薄沙下面藏着两扇合拢的壳，外面的褐纹一枚一个样。"},
	"mud_snail": {"name": "泥螺", "grounds": ["flat"], "gears": ["徒手采拾"], "value": 1,
		"sign": "泥皮上几道亮痕弯到浅水边，尽头各伏着一只薄壳泥螺。"},
	"mudskipper": {"name": "弹涂鱼", "grounds": ["flat"], "gears": ["抄网"], "value": 1,
		"sign": "两只眼睛从泥面上凸出来，小鱼用胸鳍撑了一下，跃进旁边的水洼。"},
	"prawn": {"name": "对虾", "grounds": ["flat", "bay"], "gears": ["抄网", "竹笼"], "value": 2,
		"sign": "浅水里伸出一对长须，身子一屈，虾便倒退着蹿开。"},
	"mud_crab": {"name": "青蟹", "grounds": ["flat", "bay"], "gears": ["抄网", "竹笼"], "value": 3,
		"sign": "水底黑泥被掀起一角，一对厚重的青螯护在洞口。"},
	"fiddler_crab": {"name": "招潮蟹", "grounds": ["flat"], "gears": [], "value": 0,
		"sign": "泥洞外的雄蟹举着一只格外大的螯，挥几下，退回半步。"},
	"ragworm": {"name": "沙蚕", "grounds": ["flat"], "gears": [], "value": 0,
		"sign": "翻开的泥块下露出一截分节的虫身，两侧细足波浪般划动。"},
	"mullet": {"name": "鲻鱼", "grounds": ["bay"], "gears": ["撒网", "围网"], "value": 2,
		"sign": "一群灰背鱼沿浅水掠过，忽有一条跃起，落下时拍出一圈白花。"},
	"seabass": {"name": "花鲈", "grounds": ["bay", "reef"], "gears": ["撒网", "钓线"], "value": 3,
		"sign": "小鱼被逼到水面四散，一条黑斑长鱼从水花底下一冲而过。"},
	"anchovy": {"name": "鳀鱼", "grounds": ["bay", "offshore"], "gears": ["撒网", "围网"], "value": 1,
		"sign": "一整片细鱼同时翻身，水下的银光像被风拂过一样转了方向。"},
	"swimming_crab": {"name": "梭子蟹", "grounds": ["bay", "reef"], "gears": ["竹笼", "抄网"], "value": 3,
		"sign": "一只尖壳蟹划动末尾那对扁足，离开水底游出好远。"},
	"mantis_shrimp": {"name": "虾蛄", "grounds": ["bay"], "gears": ["竹笼", "抄网"], "value": 2,
		"sign": "沙泥底的小洞里探出两只转动的眼睛，一双前肢收在头下。"},
	"cuttlefish": {"name": "乌贼", "grounds": ["bay", "reef"], "gears": ["竹笼", "抄网"], "value": 3,
		"sign": "椭圆的身子贴着沙底换了斑纹，一圈裙边似的鳍慢慢摆动。"},
	"jellyfish": {"name": "海蜇", "grounds": ["bay", "offshore"], "gears": [], "value": 0,
		"sign": "一顶浅色的伞在浪下收拢又张开，伞下垂着一团皱褶。"},
	"octopus": {"name": "章鱼", "grounds": ["reef"], "gears": ["竹笼"], "value": 3,
		"sign": "石缝边露出两列吸盘，探路的腕梢卷住碎壳又松开。"},
	"conger": {"name": "海鳗", "grounds": ["reef", "offshore"], "gears": ["钓线", "竹笼"], "value": 3,
		"sign": "水下一道长影贴底穿行，尖尖的头先钻入暗处，细尾才跟过去。"},
	"black_porgy": {"name": "黑鲷", "grounds": ["reef", "bay"], "gears": ["钓线", "撒网"], "value": 3,
		"sign": "石边一条银灰鱼侧过身子，背上一排硬刺立了起来。"},
	"rockfish": {"name": "石斑鱼", "grounds": ["reef"], "gears": ["钓线"], "value": 4,
		"sign": "礁下有块花斑忽然动了，大口一张，将贴石的小鱼吞了下去。"},
	"mussel": {"name": "贻贝", "grounds": ["reef"], "gears": [], "value": 0,
		"sign": "乌青的长壳挤成一簇，各自用一束细丝攀住礁面。"},
	"oyster": {"name": "牡蛎", "grounds": ["reef"], "gears": [], "value": 0,
		"sign": "灰白的壳一层压一层，底下一扇牢牢长在石头上。"},
	"anemone": {"name": "海葵", "grounds": ["reef"], "gears": [], "value": 0,
		"sign": "潮池里一圈软触手随水偏倒，碰到碎屑便朝中央合起。"},
	"urchin": {"name": "海胆", "grounds": ["reef"], "gears": [], "value": 0,
		"sign": "凹石里藏着一团黑刺，小浪掠过，刺尖微微摆动。"},
	"starfish": {"name": "海星", "grounds": ["reef"], "gears": [], "value": 0,
		"sign": "五条腕伏在石上，腕底密密的小管足正攀过贝壳边缘。"},
	"sea_lettuce": {"name": "石莼", "grounds": ["reef"], "gears": [], "value": 0,
		"sign": "亮绿的薄片从礁上垂进水里，每一股回浪都把它舒展开来。"},
	"large_croaker": {"name": "大黄鱼", "grounds": ["offshore"], "gears": ["围网", "钓线"], "value": 4,
		"sign": "船板下传来一阵低低的鼓噪，鱼群贴近时，转身露出淡金色的腹侧。"},
	"hairtail": {"name": "带鱼", "grounds": ["offshore"], "gears": ["钓线"], "value": 3,
		"sign": "水里闪过一道长长的银光，扁平的鱼身立着缓缓上浮。"},
	"mackerel": {"name": "鲐鱼", "grounds": ["offshore"], "gears": ["围网", "钓线"], "value": 2,
		"sign": "一群青背鱼追着小鱼穿浪，背上深色的波纹一闪就沉入水里。"},
	"spanish_mackerel": {"name": "马鲛", "grounds": ["offshore"], "gears": ["钓线", "围网"], "value": 4,
		"sign": "散乱的小鱼后面冲出一条长鱼，细尾柄一摆便赶过了船头。"},
	"pomfret": {"name": "银鲳", "grounds": ["offshore"], "gears": ["围网"], "value": 3,
		"sign": "水面下几片银盘一侧身，就只剩薄薄几道鱼背。"},
	"squid": {"name": "枪乌贼", "grounds": ["offshore"], "gears": ["钓线"], "value": 2,
		"sign": "尖尾长身的软鱼顺着船影游来，两条长触腕忽地伸向饵边。"},
	"porpoise": {"name": "江豚", "grounds": ["bay", "offshore"], "gears": [], "value": 0,
		"sign": "船旁传来一声短促的换气声，一截圆滑的灰背拱出海面又沉了下去。"},
}

static func species_at(ground: String) -> Array[String]:
	var found: Array[String] = []
	for id in SPECIES:
		if ground in SPECIES[id].grounds:
			found.append(id)
	return found
