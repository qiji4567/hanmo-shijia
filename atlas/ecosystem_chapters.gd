extends RefCounted

# Wildlife ecosystem chapters from the design document.
# Each site keeps local species, food relations and seasonal notes.
# Observation text and global fauna pools read this table.
# Hunt stages, carcass sharing and population ledgers live in ecosystem_sim.gd.

const GROUP_LABELS := {
	"mother_young": "母仔家庭",
	"kin": "亲缘群体",
	"clan": "稳定成员分开活动",
	"gathering": "临时聚集",
	"colony": "繁殖群落",
	"solitary": "独行",
	"pair": "成对",
}

# Planet-menu destinations and Chinese field stops that enact the chapters.
const SITES := [
	{
		"id": "serengeti",
		"name": "塞伦盖蒂—马拉",
		"place": "塞伦盖蒂草原",
		"habitat": "东非草原",
		"question": "雨落在哪一片草场，角马先走还是水牛先走？",
		"position": Vector2(34.83, -2.33),
		"detail": "东非草原。雨季短草原返青，旱季迁徙群移向较湿润处；可观察水牛、角马、斑马、狮与斑鬣狗。",
		"species": ["zebra", "wildebeest", "buffalo", "lion", "hyena", "thomson_gazelle", "giraffe", "cheetah", "warthog", "vulture"],
		"food_webs": [
			"青草 → 蓝角马 → 狮子或斑鬣狗",
			"短草嫩叶 → 汤氏瞪羚 → 猎豹",
			"溺亡角马 → 白背兀鹫与部分鱼类",
		],
		"season": "雨季南部短草原返青，迁徙角马可集中产仔；旱季迁徙群可向西部与北部较湿润地区移动，当地水牛仍在自己的活动范围内找草找水。",
	},
	{
		"id": "kanha",
		"name": "卡纳",
		"place": "卡纳季风林",
		"habitat": "印度季风林",
		"question": "同一片林缘，为何养得起野牛、鹿群、虎和豺？",
		"position": Vector2(80.65, 22.28),
		"detail": "印度中央邦卡纳。娑罗树林、竹林、草地与水源相连；可观察印度野牛、花鹿、孟加拉虎与豺。",
		"species": ["chital", "tiger", "gaur", "dhole", "boar", "sambar", "langur", "sloth_bear"],
		"food_webs": [
			"草本植物 → 花鹿 → 孟加拉虎或豺",
			"灌木嫩枝叶 → 水鹿 → 孟加拉虎",
			"林木落果 → 野猪 → 孟加拉虎；叶猴落叶 → 花鹿",
		],
		"season": "干热季节比较仍有水的林地和外围草地；季风降雨和冬季草木变化会重新分配草本与木本食物。",
	},
	{
		"id": "ne_tiger",
		"name": "东北虎豹国家公园",
		"place": "东北虎豹林区",
		"habitat": "中国东北林区",
		"question": "虎和豹吃相似的猎物，怎样看出它们的食谱差异？",
		"position": Vector2(131.15, 43.55),
		"detail": "吉林与黑龙江交界的针阔混交林。东北虎与东北豹共享部分猎物，食谱占比有别。",
		"species": ["amur_tiger", "amur_leopard", "siberian_roe", "deer", "boar", "black_bear", "sable", "river_otter"],
		"food_webs": [
			"森林坚果、地下根茎 → 野猪 → 东北虎",
			"林缘嫩枝叶 → 西伯利亚狍或梅花鹿 → 东北豹或东北虎",
			"植物种子与草本 → 小型啮齿动物 → 紫貂；鱼 → 欧亚水獭",
		],
		"season": "春夏林缘返青；秋季坚果改变熊与野猪的觅食地；冬季草本被雪盖住，低枝仍可利用。",
		"field_region": ["东北虎豹林区", 131.15, 43.55, "woodland"],
	},
	{
		"id": "yellowstone",
		"name": "黄石",
		"place": "黄石河谷",
		"habitat": "北美山地草甸",
		"question": "野牛、田鼠、渡鸦怎样利用同一条河谷？",
		"position": Vector2(-110.55, 44.60),
		"detail": "北美黄石北部河谷。开阔草甸、林缘与河岸相连；可观察野牛、马鹿、灰狼与渡鸦。",
		"species": ["bison", "elk", "wolf", "raven", "coyote", "vole", "beaver", "brown_bear"],
		"food_webs": [
			"草和莎草 → 北美马鹿 → 灰狼",
			"草 → 山地田鼠 → 郊狼",
			"北美马鹿或美洲野牛的尸体 → 灰熊、渡鸦、郊狼；柳枝 → 河狸",
		],
		"season": "入冬后一部分马鹿下移到低海拔越冬区；春季出穴灰熊可利用冬亡兽尸，鹿群进入产仔期。",
	},
	{
		"id": "katmai",
		"name": "卡特迈",
		"place": "布鲁克斯鲑鱼河",
		"habitat": "阿拉斯加鲑鱼河",
		"question": "为什么同一头熊七月守瀑布，九月却去下游？",
		"position": Vector2(-155.85, 58.56),
		"detail": "阿拉斯加布鲁克斯河。红鲑洄游时熊、雕与鸥在瀑布和缓流之间改换位置。",
		"species": ["sockeye", "brown_bear", "bald_eagle", "gull", "rainbow_trout", "osprey"],
		"food_webs": [
			"湖中浮游动物 → 红鲑幼鱼",
			"暴露的红鲑卵 → 虹鳟",
			"成年红鲑 → 棕熊；死鲑及残肉 → 灰翅鸥、白头海雕；活鱼 → 鹗",
		],
		"season": "七月上溯红鲑聚在瀑布下；八月活鱼分散产卵；九月衰弱或死亡的红鲑在下游缓流聚集。",
	},
	{
		"id": "barro",
		"name": "巴罗科罗拉多岛",
		"place": "巴罗科罗拉多岛",
		"habitat": "巴拿马雨林",
		"question": "一颗种子被吃、被埋还是发芽，由谁决定？",
		"position": Vector2(-79.85, 9.15),
		"detail": "巴拿马加通湖中的森林岛。树冠猴群、林下刺豚鼠与果蝠共同利用熟果与落果。",
		"species": ["agouti", "howler", "ocelot", "macaw", "fruit_bat", "peccary"],
		"food_webs": [
			"棕榈种子 → 中美刺豚鼠 → 虎猫",
			"熟榕果 → 牙买加果蝠；榕果和嫩叶 → 披肩吼猴",
			"落果与昆虫 → 领西貒",
		],
		"season": "约十二月中旬至四月底为干季，熟果树变少时果蝠飞得更远；五月至十二月中旬为雨季。",
	},
	{
		"id": "pantanal",
		"name": "潘塔纳尔",
		"place": "潘塔纳尔湿地",
		"habitat": "巴西季节性湿地",
		"question": "什么时候鱼能进树林，什么时候水鸟能到浅塘捕鱼？",
		"position": Vector2(-56.90, -17.00),
		"detail": "巴西潘塔纳尔。水位决定草洲、林岛与浅塘的连通；可观察水豚、美洲豹、凯门鳄与鹳。",
		"species": ["capybara", "jaguar", "caiman", "jabiru", "macaw", "marsh_deer", "giant_otter", "pacu"],
		"food_webs": [
			"岸边草 → 水豚 → 美洲豹",
			"鱼、昆虫 → 巴拉圭凯门鳄 → 美洲豹",
			"棕榈落果 → 帕库鱼；浅水鱼 → 裸颈鹳或巨獭",
		],
		"season": "涨水时河道与洪泛林连通；退水时部分鱼留在浅塘，裸颈鹳更易觅食育雏。",
	},
	{
		"id": "monterey",
		"name": "蒙特雷",
		"place": "蒙特雷藻林",
		"habitat": "加州近岸巨藻林",
		"question": "海獭就在岸边，为什么有些礁石还是长不出巨藻？",
		"position": Vector2(-121.90, 36.62),
		"detail": "加州蒙特雷近岸岩礁。巨藻、紫海胆与南方海獭构成藻林恢复的关键链条。",
		"species": ["kelp", "urchin", "sea_otter", "tern", "abalone", "wolf_eel"],
		"food_webs": [
			"巨藻 → 紫海胆 → 南方海獭或狼鳗",
			"巨藻的漂落藻片 → 红鲍 → 南方海獭",
			"硬壳猎物 → 狼鳗",
		],
		"season": "冬季风浪可扯下藻叶；春季光照改善后，若幼藻存活，藻冠可在夏季扩张。",
	},
	{
		"id": "svalbard",
		"name": "斯瓦尔巴",
		"place": "斯瓦尔巴峡湾",
		"habitat": "北极海冰与苔原",
		"question": "冰给谁提供猎场，冰下的雪穴又保护谁？",
		"position": Vector2(16.05, 78.25),
		"detail": "斯匹次卑尔根附近峡湾与苔原。环斑海豹在海冰雪穴育幼，北极熊在冰面狩猎。",
		"species": ["ringed_seal", "polar_bear", "arctic_fox", "caribou", "arctic_cod", "bearded_seal", "little_auk", "ptarmigan"],
		"food_webs": [
			"冰下甲壳动物或极地鳕 → 环斑海豹 → 北极熊",
			"桡足类 → 小海雀",
			"苔原植物的芽叶 → 岩雷鸟 → 北极狐；浮冰 → 髯海豹",
		],
		"season": "早春海冰积雪足时环斑海豹能在雪穴哺乳；夏季小海雀育雏，入冬后草场覆雪或结冰壳。",
	},
	{
		"id": "saguaro",
		"name": "萨瓜罗",
		"place": "萨瓜罗仙人掌林",
		"habitat": "索诺兰沙漠",
		"question": "同一株巨柱仙人掌怎样依次养活访花者、食果者和洞巢鸟？",
		"position": Vector2(-110.73, 32.18),
		"detail": "亚利桑那索诺兰沙漠。巨柱仙人掌的花、果与旧巢洞在不同时间养活访花者、食果者与洞巢鸟。",
		"species": ["longnose_bat", "cottontail", "cactus_wren", "coyote", "gila_woodpecker", "whitewing_dove", "elf_owl", "harris_hawk"],
		"food_webs": [
			"巨柱仙人掌花蜜 → 小长鼻蝠、白翅哀鸽",
			"草叶 → 沙漠棉尾兔 → 栗翅鹰或郊狼",
			"巨柱仙人掌果肉 → 仙人掌鹪鹩、郊狼；旧洞 → 姬鸮",
		],
		"season": "约四月底至六月初开花；六月末至七月初果实成熟，种子遇夏季降雨才有萌发机会。",
	},
]

const SPECIES_NOTES := {
	"buffalo": {"group": "kin", "roles": ["觅食地", "水源", "休息地"],
		"food": "主要吃草。落单、虚弱或年幼的水牛可能被狮子捕获，牛群也可能转身驱赶狮子。",
		"activity": "牛群在草地与水源之间来往。雌兽和牛犊常在一起，部分成年雄兽另成小群。"},
	"wildebeest": {"group": "kin", "roles": ["觅食地", "迁徙通道", "水源"],
		"food": "偏好富含绿叶的草。为狮子、斑鬣狗提供猎物，渡河死亡的个体还会养活鱼和鸟。",
		"activity": "迁徙群可随水草分合，母兽与幼仔保持联系。当地也有留居群。"},
	"zebra": {"group": "kin", "roles": ["觅食地", "休息地"],
		"food": "能利用较高、较粗的草。与角马既共享草场，也会因同一片草的消耗而改变去向。",
		"activity": "家庭群可以临时汇成大群，成员在移动、休息时仍会寻找彼此。"},
	"thomson_gazelle": {"group": "kin", "roles": ["觅食地"],
		"food": "吃短嫩的草和其他草本植物，是猎豹和斑鬣狗可利用的猎物。",
		"activity": "常在开阔地结群觅食，利用大群食草动物经过后的部分草场。"},
	"lion": {"group": "kin", "roles": ["觅食地", "休息地", "育幼地"],
		"food": "伏击角马、斑马等，也可捕水牛。独猎、合猎和争夺其他捕食者的猎物都可能发生。",
		"activity": "母狮亲族与幼狮构成狮群核心。雄狮可组成联盟，成员可各自在领地内活动。"},
	"hyena": {"group": "clan", "roles": ["巢区", "觅食地", "往返通道"],
		"food": "主动捕猎也食腐。到场的同伴数、狮群组成和尸体余量，影响是否上前争食。",
		"activity": "同一氏族共享领地，成员会分头远行。哺乳雌兽要在觅食地与公共巢区之间往返。"},
	"gaur": {"group": "mother_young", "roles": ["林缘", "草地", "林地"],
		"food": "会吃草，也取食树叶和嫩梢。不同季节的草料与木本食物占比有变化。",
		"activity": "雌兽和幼兽常成群，成年雄兽也会独行。在林内、林缘与开阔草场间移动。"},
	"chital": {"group": "kin", "roles": ["林缘", "草地"],
		"food": "以草和其他植物为食。可利用叶猴进食时掉落的植物，也是虎和豺的猎物。",
		"activity": "在林缘与草地成群活动，树下有落叶和果实时可停留觅食。"},
	"tiger": {"group": "solitary", "roles": ["隐蔽接近地", "育幼地", "猎物到场处"],
		"food": "捕食花鹿、水鹿、野猪等。带仔母虎还需照护幼仔，离巢觅食有时间成本。",
		"activity": "成年虎多独行，母虎会带幼崽。林缘的掩护和猎物到场时间影响接近机会。"},
	"dhole": {"group": "kin", "roles": ["巢区", "觅食地"],
		"food": "捕食花鹿、水鹿等有蹄类。遇到虎或豹时，争用猎物会影响取食的地点和时间。",
		"activity": "群体成员可协作追捕猎物、照料幼崽。外出觅食的成员与留在巢区的成员可不同。"},
	"boar": {"group": "mother_young", "roles": ["林地", "翻土觅食地"],
		"food": "吃地下植物和果实，也会摄取动物性食物。是虎可利用的猎物之一。",
		"activity": "雌兽常带幼仔组成群体，成年雄兽较常独行，能在林下翻土。"},
	"amur_tiger": {"group": "mother_young", "roles": ["连通林地", "猎物地", "育幼地"],
		"food": "在当地食谱中，野猪、狍和梅花鹿都很重要。成年野猪、幼猪遭遇时的风险不同。",
		"activity": "多独行，带仔母虎与幼虎组成暂时家庭。活动需要连通的林地与足够的猎物。"},
	"amur_leopard": {"group": "mother_young", "roles": ["林地", "育幼地"],
		"food": "地方食性研究在其粪便中常检出狍和梅花鹿，也检出野猪等其他猎物。",
		"activity": "多单独活动，母豹照顾幼仔。与虎的活动区可以重叠，出现时间和地点有差异。"},
	"siberian_roe": {"group": "solitary", "roles": ["林缘", "灌丛", "林间空地"],
		"food": "取食嫩叶、嫩梢和草本。是虎、豹均能利用的中型猎物。",
		"activity": "在林缘、灌丛和林间空地活动，个体或小群利用近地食物。"},
	"deer": {"group": "kin", "roles": ["林地", "开阔地交界"],
		"food": "吃草本与木本嫩枝叶。草本被雪覆盖后，仍能接触到的枝条可供取食。",
		"activity": "以林地和开阔地交界处为活动场所，群体组成随季节和性别改变。"},
	"bison": {"group": "kin", "roles": ["河谷", "草原", "越冬地"],
		"food": "主食草和莎草，冬季摆动头颈扫雪觅食。狼可捕杀牛犊，也利用自然死亡的野牛。",
		"activity": "牛群利用河谷和草原。母牛与幼崽成群，成年公牛也会单独活动。"},
	"elk": {"group": "kin", "roles": ["山地草甸", "河谷越冬地"],
		"food": "暖季取食青草和草本植物，也采食灌木嫩枝。是当地灰狼的重要猎物。",
		"activity": "夏季多群利用山地草甸。入冬部分鹿群沿河谷移向较低海拔。"},
	"wolf": {"group": "kin", "roles": ["巢区", "猎场", "领地"],
		"food": "协作捕猎北美马鹿，也会取食野牛尸体。弃食处可持续供养多种食腐动物。",
		"activity": "家庭群共同育幼、保卫领地。部分个体会离开出生群寻找新领地。"},
	"raven": {"group": "pair", "roles": ["尸体取食点", "繁殖地"],
		"food": "杂食，能啄取狼捕食后暴露的肌肉与内脏，也会在其他食物丰富处活动。",
		"activity": "繁殖时成对活动。大型尸体出现后，多只可从各处飞来取食。"},
	"coyote": {"group": "pair", "roles": ["开阔草甸", "谷地"],
		"food": "主要捕捉田鼠、小鼠和兔，也吃腐肉。接近狼的猎物时会面对对方驱赶。",
		"activity": "开阔草甸和谷地常见，可单独觅食，也有配偶或家庭群。"},
	"sockeye": {"group": "gathering", "roles": ["淡水育肥地", "海洋育肥地", "产卵床", "洄游通道"],
		"food": "幼鱼利用浮游动物，海洋期积累能量，成年鱼重入淡水后停食，产卵后死亡。",
		"activity": "幼鱼在淡水湖育肥后入海，成年鱼洄游时可成群聚在瀑布下。"},
	"brown_bear": {"group": "gathering", "roles": ["瀑布捕鱼点", "下游缓流", "育幼地"],
		"food": "夏季在瀑布捕活鱼，秋季在缓水中捞衰弱或死亡的鲑鱼，也吃植物。",
		"activity": "多独行或母带幼。红鲑集中时多只会共用河段，并争夺收益高的位置。"},
	"bald_eagle": {"group": "pair", "roles": ["河岸观察点", "浅水尸体"],
		"food": "捕鱼也食腐，既能利用可接近的活鱼，也可啄食岸边和浅水中的死鲑。",
		"activity": "沿河岸和湖畔活动，可从岸树观察水面或尸体。"},
	"agouti": {"group": "solitary", "roles": ["落果地", "埋藏点", "隐蔽处"],
		"food": "将棕榈种子分散埋藏。部分储粮被找回吃掉，遗留下的种子则有机会发芽。",
		"activity": "白天在林地捡拾落果，常单独活动，受惊时躲进浓密植被。"},
	"howler": {"group": "kin", "roles": ["树冠觅食", "结果树"],
		"food": "吃嫩叶、花和熟果。猴群停留的树随食物变化，一棵结果的榕树就能引来多只。",
		"activity": "群居树冠，清晨的吼声能传很远，幼猴会紧抓母猴的毛。"},
	"ocelot": {"group": "mother_young", "roles": ["林下小径", "育幼地"],
		"food": "捕食刺豚鼠等动物。食物短缺会让刺豚鼠延长觅食时间，增加相遇风险。",
		"activity": "偏在黄昏和夜间沿林下小径独自移动，母兽会带幼崽活动。"},
	"jaguar": {"group": "solitary", "roles": ["河岸林", "湿地"],
		"food": "捕食水豚和凯门鳄，部分河段也常捕鱼。食物组成随猎物和地点而变。",
		"activity": "活动范围可跨河岸林和湿地，多独行。猎物密集处个体活动范围可重叠。"},
	"caiman": {"group": "gathering", "roles": ["河道", "池塘", "浅水边"],
		"food": "当地旱季胃含物调查以昆虫和鱼为主。它在食物网中也会被美洲豹捕食。",
		"activity": "栖息于河道、池塘和浅水边。退水使一些个体聚到尚有水的地点。"},
	"jabiru": {"group": "colony", "roles": ["巢树", "浅水觅食地"],
		"food": "涉过浅水捕捉鱼等水生动物。退水把鱼留在浅塘时，亲鸟更易找到食物。",
		"activity": "在树上营大巢，成鸟往返巢树与浅水觅食地，亲鸟照料雏鸟。"},
	"kelp": {"group": "colony", "roles": ["藻冠", "藻柄水层", "礁石固着器"],
		"food": "利用阳光合成有机物，吸收水中营养盐。活藻与脱落藻片都供动物取食。",
		"activity": "固着器紧贴浅海礁石，长藻柄向上伸展，在透光的海面形成藻冠。"},
	"urchin": {"group": "gathering", "roles": ["岩面", "裂隙", "裸露海床"],
		"food": "吃漂落藻片。漂藻稀少时可主动刮食活藻。海獭和狼鳗均能取食海胆。",
		"activity": "生活在岩面与裂隙，可躲藏等候漂藻，也会聚集在裸露的海床上。"},
	"sea_otter": {"group": "mother_young", "roles": ["海面休息地", "海底觅食地", "育幼地"],
		"food": "吃海胆、鲍、蟹等。个体食谱有差异，有些专找仍富含营养的海胆。",
		"activity": "在近岸海面休息与照料幼崽，成体潜到海底捕食后仰浮水面进餐。"},
	"ringed_seal": {"group": "mother_young", "roles": ["呼吸孔", "雪穴育幼地", "冰下猎场"],
		"food": "潜水捕食极地鳕和小型甲壳动物。北极熊利用冰面狩猎，北极狐也会寻找海豹幼仔。",
		"activity": "用前鳍爪保持冰面呼吸孔畅通，早春雌兽在固定海冰上的雪穴产下一仔。"},
	"polar_bear": {"group": "mother_young", "roles": ["海冰猎场", "雪穴产仔地"],
		"food": "从海冰接近海豹，或在呼吸孔边守候。残留的海豹组织也能为北极狐提供一餐。",
		"activity": "多数时候独行，母熊在雪穴中产仔，春天带幼熊离开产穴。"},
	"arctic_fox": {"group": "mother_young", "roles": ["苔原", "鸟崖", "海岸洞穴"],
		"food": "夏季捕食鸟和鸟卵，并藏起剩余食物。冬天也会取食驯鹿尸体或海豹残骸。",
		"activity": "往来苔原、鸟崖和海岸，春末至初夏在土坡或岩石下的洞穴育幼。"},
	"caribou": {"group": "kin", "roles": ["沿海谷地", "苔原觅食地"],
		"food": "夏天吃草本植物，冬天刨雪寻找植被。雨后结成的地面冰层会阻碍取食。",
		"activity": "在沿海谷地和苔原独行或结成小群，夏初母鹿在陆地产仔。"},
	"longnose_bat": {"group": "gathering", "roles": ["洞穴", "开放的花"],
		"food": "舔食花蜜、摄取花粉，在不同植株间传粉。其作用取决于迁抵时当地还有多少花。",
		"activity": "季节性利用洞穴和矿洞，夜间外出寻找开放的花。"},
	"cottontail": {"group": "solitary", "roles": ["灌丛阴凉处", "开阔取食地"],
		"food": "啃食草叶和其他植物。离开灌丛取食时，可能遇到猛禽或郊狼。",
		"activity": "栖息于灌丛与开阔地交界，炎热天气多在阴凉处休息，趁凉外出。"},
	"cactus_wren": {"group": "pair", "roles": ["带刺植被巢", "歇宿巢", "果实取食点"],
		"food": "捕虫并取食巨柱仙人掌果实，排出的完整种子有机会在新地点萌发。",
		"activity": "配偶在带刺植被中合作筑巢，也会另造歇宿巢以躲避极端天气。"},
	"gila_woodpecker": {"group": "pair", "roles": ["仙人掌茎洞", "果实与昆虫取食点"],
		"food": "吃昆虫、浆果和仙人掌果实。迁出后，留下的巢洞能被其他鸟利用。",
		"activity": "成对在巨柱仙人掌茎侧啄洞育雏，厚实茎部能缓冲外界温度变化。"},
	"capybara": {"group": "kin", "roles": ["水边", "草地", "林斑树荫"],
		"food": "在裸露草地吃草。涨水后可利用其他湿地植物，也是美洲豹的猎物。",
		"activity": "成群来往于水边、草地和有树荫的林斑，成年雌兽可轮流看护幼仔。"},
	"macaw": {"group": "pair", "roles": ["树冠", "棕榈果实", "树洞巢"],
		"food": "啄开硬果取食种仁。食物丰富时，合适的巢洞仍可限制繁殖。",
		"activity": "在有老树与棕榈的林地活动，繁殖对利用高大树木的天然树洞。"},
	"gull": {"group": "gathering", "roles": ["浅水", "岸滩尸体"],
		"food": "机会性取食，在河岸啄食死亡红鲑及熊吃剩的鱼块。",
		"activity": "可成群聚在浅水及鱼尸积聚的岸滩，随食物重新分布。"},
	"arctic_cod": {"group": "gathering", "roles": ["冰下水域"],
		"food": "冰下甲壳动物链条的一环，也被环斑海豹捕食。",
		"activity": "在北极海域浅层活动。"},
	"tern": {"group": "colony", "roles": ["近岸上空", "水面"],
		"food": "从空中俯冲抓取接近水面的鱼。",
		"activity": "急转时能看到叉形尾和尖长的翼。"},
	"giraffe": {"group": "kin", "roles": ["疏林", "树冠取食"],
		"food": "以树木和灌木的叶、嫩梢为主，可利用多数地面食草动物够不到的食物。",
		"activity": "疏林中松散结群，个体会离群，也会加入沿途的其他群体。"},
	"cheetah": {"group": "mother_young", "roles": ["开阔地", "追逐通道"],
		"food": "能追捕瞪羚。若追逐失败便损失体力，即便捕获猎物，也可能被大型食肉兽夺走。",
		"activity": "母兽带仔或单独生活，部分雄兽结成小联盟。开阔地有利于观察猎物。"},
	"warthog": {"group": "mother_young", "roles": ["草地", "洞穴"],
		"food": "偏重植物的杂食动物。吃青草，也挖食地下根茎。",
		"activity": "雌兽和幼仔常一同行动，夜间或遇险时利用洞穴。"},
	"vulture": {"group": "gathering", "roles": ["开阔地上空", "尸体", "河边"],
		"food": "吃角马等大型动物的尸体。河水中的尸体只有在可接近的位置才可供鸟取食。",
		"activity": "在开阔地上空搜寻，个体可在同一具尸体旁聚集。"},
	"sambar": {"group": "solitary", "roles": ["林地", "水源"],
		"food": "吃灌木嫩枝、叶和草本植物。当地大型捕食者的食物包括水鹿。",
		"activity": "利用有掩护的林地，常见单只或小群。"},
	"langur": {"group": "kin", "roles": ["树冠"],
		"food": "吃叶、果与花。进食时掉落的部分枝叶能被下方的花鹿利用。",
		"activity": "成群利用树冠，活动和休息的位置受可食叶片和树冠连接影响。"},
	"sloth_bear": {"group": "mother_young", "roles": ["林地", "开阔地"],
		"food": "偏爱蚂蚁、白蚁，也吃果实。同一区域有大型食肉兽时，它仍可依靠完全不同的食物。",
		"activity": "林地与开阔地间活动，成兽多独行，母熊可带幼仔外出。"},
	"black_bear": {"group": "mother_young", "roles": ["林内", "果实地"],
		"food": "杂食，能利用坚果、果实、昆虫或腐肉。果实丰歉会改变可用的秋季食物。",
		"activity": "林内活动，多独行或母兽带仔。寒季可进入冬眠。"},
	"sable": {"group": "solitary", "roles": ["林下", "倒木"],
		"food": "可捕食小型哺乳动物，也会利用浆果等植物食物。",
		"activity": "活动于林下、树木和倒木之间，多独行。"},
	"river_otter": {"group": "mother_young", "roles": ["溪流", "河岸"],
		"food": "主要利用鱼类，也会取食其他水生动物。",
		"activity": "沿溪流与河岸移动，成兽多独行，母兽会带幼仔在水边活动。"},
	"vole": {"group": "gathering", "roles": ["潮湿草甸", "雪下通道"],
		"food": "以草为主，是郊狼等捕食者的小型猎物。",
		"activity": "潮湿草甸和河岸草地提供藏身处。冬季可在雪下通道内活动。"},
	"beaver": {"group": "kin", "roles": ["缓流", "河岸植被", "坝"],
		"food": "吃柳树嫩枝、树皮和草本。截留水流形成浅池，改变植被能利用的水分。",
		"activity": "一家活动于缓流和河岸植被交界处，在适宜河段营巢或筑坝。"},
	"rainbow_trout": {"group": "gathering", "roles": ["湖泊", "河道", "产卵床"],
		"food": "摄取水生昆虫、小鱼及暴露的红鲑卵。",
		"activity": "往来湖泊与河道。鲑鱼产卵时，一些个体汇入河道。"},
	"osprey": {"group": "pair", "roles": ["开阔水面"],
		"food": "从空中俯冲抓取接近水面的鱼。",
		"activity": "在开阔水面上空盘旋或悬停，觅食常由单鸟完成。"},
	"fruit_bat": {"group": "gathering", "roles": ["树洞", "熟果树"],
		"food": "以榕果等果实为食，种子可随粪便落到别处。",
		"activity": "白天群栖，夜里摘下熟果衔到另一棵树上取食。"},
	"peccary": {"group": "kin", "roles": ["林下", "落果地"],
		"food": "吃落地的果实、种子，也会吃昆虫幼虫和小动物。",
		"activity": "白天小群穿过林下，在树根之间拱动落叶。"},
	"marsh_deer": {"group": "kin", "roles": ["浅沼", "草洲"],
		"food": "选择水草的叶、嫩部和花。",
		"activity": "在有挺水植物的浅沼和草洲活动，水淹深度改变可利用的地块。"},
	"giant_otter": {"group": "kin", "roles": ["河段", "河岸洞穴"],
		"food": "在水下捕鱼。鱼群可进入新淹没的支流和林地。",
		"activity": "家庭群沿河段活动，在河岸使用洞穴。"},
	"pacu": {"group": "gathering", "roles": ["洪泛林", "河道"],
		"food": "吃落水棕榈果，部分种子完整排出。",
		"activity": "水位高时能游入被淹的岸边林地。"},
	"abalone": {"group": "solitary", "roles": ["岩缝", "漂藻"],
		"food": "借触须察觉漂藻，再用腹足夹住食用。",
		"activity": "以腹足紧贴礁石，常在固定岩缝附近活动。"},
	"wolf_eel": {"group": "pair", "roles": ["岩洞", "守卵处"],
		"food": "用强健的颚和牙处理海胆、蟹等硬壳猎物。",
		"activity": "成对个体能长期使用同一岩洞，双亲在洞中照看卵团。"},
	"bearded_seal": {"group": "mother_young", "roles": ["浮冰", "浅海"],
		"food": "靠发达的胡须在海底寻找贝类、虾蟹等食物，也吃鱼。",
		"activity": "常在较浅海域的浮冰上独自休息，春季雌兽在浮冰产仔。"},
	"little_auk": {"group": "colony", "roles": ["碎石坡巢", "海面"],
		"food": "入海潜水捕食桡足类等小型甲壳动物，再带回巢喂雏。",
		"activity": "夏季在沿海碎石坡群居繁殖。"},
	"ptarmigan": {"group": "solitary", "roles": ["苔原", "早融地面"],
		"food": "啄食苔原植物的芽、叶和珠芽。",
		"activity": "终年留在群岛，繁殖季雄鸟占区。"},
	"whitewing_dove": {"group": "pair", "roles": ["花", "成熟果实"],
		"food": "取蜜时传粉，也吃果肉。",
		"activity": "春季在巨柱仙人掌林繁殖，白天来往于不同植株。"},
	"elf_owl": {"group": "pair", "roles": ["仙人掌洞穴"],
		"food": "白天隐蔽休息，入夜主要捕食甲虫和蛾类等节肢动物。",
		"activity": "春季回到索诺兰沙漠繁殖，可占用啄木鸟留下的洞穴。"},
	"harris_hawk": {"group": "kin", "roles": ["灌丛", "巢"],
		"food": "捕食兔、鼠和蜥蜴，有时合力把藏在浓密灌木中的猎物赶出。",
		"activity": "繁殖配偶可与其他成年成员同处一群，共同育幼。"},
	"fox": {"group": "solitary", "roles": ["林缘", "草地", "灌丛"],
		"food": "捕小型啮齿动物，也可食果和腐肉。",
		"activity": "平时常单独搜食，繁殖期与巢穴和幼仔关联。"},
}

static func site_by_place(place: String) -> Dictionary:
	for site in SITES:
		if site.place == place or site.name == place:
			return site
	return {}

static func site_near(lonlat: Vector2, within_deg: float = 2.5) -> Dictionary:
	var best := {}
	var best_d := within_deg * within_deg
	for site in SITES:
		var p: Vector2 = site.position
		var d := Vector2(wrapf(p.x - lonlat.x, -180., 180.), p.y - lonlat.y).length_squared()
		if d < best_d:
			best_d = d
			best = site
	return best

static func note_for(id: String) -> Dictionary:
	return SPECIES_NOTES.get(id, {})

static func observation_lines(id: String, term: int = -1, site: Dictionary = {}) -> String:
	var note: Dictionary = note_for(id)
	if note.is_empty():
		return ""
	var group: String = GROUP_LABELS.get(str(note.get("group", "")), "")
	var roles: Array = note.get("roles", [])
	var lines: PackedStringArray = []
	if group != "":
		lines.append("群体关系　%s" % group)
	if not roles.is_empty():
		lines.append("活动地点　%s" % "、".join(PackedStringArray(roles)))
	if note.has("food"):
		lines.append("食物关系　%s" % str(note.food))
	if note.has("activity"):
		lines.append(str(note.activity))
	if term >= 0:
		var seasonal := season_hint(id, term, site)
		if seasonal != "":
			lines.append("物候　%s" % seasonal)
	return "\n".join(lines)

static func season_hint(id: String, term: int, site: Dictionary = {}) -> String:
	# term index follows Almanac.TERMS (立春=0 … 大寒=23).
	if site.is_empty() or not (id in site.get("species", [])):
		var matches: Array = []
		for entry in SITES:
			if id in entry.species:
				matches.append(entry)
		if matches.size() == 1:
			site = matches[0]
		else:
			# Shared species (bear, coyote, macaw…) need the visited site; skip wrong copy.
			return ""
	match str(site.id):
		"serengeti":
			return "当地雨季倾向" if term >= 6 and term <= 14 else "当地旱季倾向；迁徙群可能已离开南部短草原"
		"katmai":
			if term >= 10 and term <= 13:
				return "约合盛夏，熊多在瀑布争夺活鱼"
			if term >= 14 and term <= 17:
				return "约合初秋，下游缓流聚集衰弱或死亡的鲑鱼"
			return "鲑鱼尚未大规模上溯或已过主季"
		"pantanal":
			return "对应涨水期思路：鱼可进洪泛林" if term >= 6 and term <= 14 else "对应退水期思路：浅塘更利于涉禽捕鱼"
		"saguaro":
			if term >= 4 and term <= 8:
				return "约合开花季，访花者最活跃"
			if term >= 9 and term <= 12:
				return "约合果实成熟季，食果者与种子传播更常见"
			return "花果季已过，洞巢鸟仍可能利用旧啄木鸟洞"
		"monterey":
			return "对应冬季风浪后的漂藻与幼藻窗口" if term >= 18 or term <= 2 else "对应藻冠可扩张的暖季"
		"svalbard":
			return "对应早春育幼季对海冰与积雪的依赖" if term >= 0 and term <= 5 else "对应极昼育雏或入冬覆雪"
		_:
			return str(site.get("season", ""))

static func field_regions() -> Array:
	var regions: Array = []
	for site in SITES:
		if site.has("field_region"):
			regions.append(site.field_region)
	return regions
