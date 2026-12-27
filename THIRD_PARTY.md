# 素材来源与再分发

复用本项目时，保留所用资源对应的署名与许可文本。游戏中的现代地貌、卫星地表和水系各有独立来源，下表给出它们在仓库中的文件名。

| 文件 | 来源、加工与分发条件 |
| --- | --- |
| `atlas/regional_relief_1m.bin` | NOAA NGDC，Amante 与 Eakins（2009），ETOPO1 Ice Surface，1 弧分节点高程。截取东经 73°–133°、北纬 14°–54°的 3601×2401 个节点，北向上，以米为单位的小端 int16，使用 zlib 压缩。NOAA 允许免费使用与再分发。[数据、许可及原始报告引用](https://coastwatch.pfeg.noaa.gov/erddap/griddap/etopo180.html) |
| `atlas/planet_summer.jpg` | NASA Earth Observatory，Reto Stöckli。Blue Marble Next Generation 的 2004 年 7 月全球月合成地表、地形及水深图，从 21600×10800 重采样为 14400×7200。[项目及署名](https://science.nasa.gov/earth/earth-observatory/blue-marble-next-generation/base-topography-bathymetry/) · [原始影像](https://assets.science.nasa.gov/content/dam/science/esd/eo/images/bmng/bmng-topography-bathymetry/july/world.topo.bathy.200407.3x21600x10800.jpg) |
| `atlas/planet_clouds.jpg` | NASA Goddard Space Flight Center，Reto Stöckli、Robert Simmon。Blue Marble 2002 的 MODIS 全球合成云层，游戏中用于云体和云影。[项目及署名](https://science.nasa.gov/earth/earth-observatory/the-blue-marble-true-color-global-imagery-at-1km-resolution/) · [原始云图](https://assets.science.nasa.gov/content/dam/science/esd/eo/content-feature/bluemarble/images/cloud_combined_2048.jpg) |
| `atlas/planet_relief.png` | 从下列 ETOPO 全球高程重排为以西经 180° 为左边缘的北向上灰度图，供全球地表光照和海底水深着色使用。[示例数据](https://github.com/matplotlib/basemap/tree/develop/doc/examples) · [随附许可](atlas/Basemap-examples-LICENSE.txt) |
| `atlas/planet_regions.bin` | 海陆、大洲和海域采用公共领域的 **Natural Earth** 1:50m 陆地、海洋地理区及 1:110m 自然地理区数据。地理检索网格的经纬间隔为 1/6°，岛屿按陆地轮廓标注。Made with Natural Earth. [物理地理数据](https://www.naturalearthdata.com/downloads/50m-physical-vectors/) · [使用条款](https://www.naturalearthdata.com/about/terms-of-use/) |
| `atlas/planet_regions.bin` 板块图层 | 来源为 **Peter Bird** 的 PB2002 模型（2003），及 **Hugo Ahlenius / Nordpil** 整理、csterling 转换的 GeoJSON。板块归属采用栅格采样，241 段边界折线的顶点精度为 0.01°。衍生板块数据按 Open Data Commons Attribution License 1.0 提供。分发时保留来源和许可说明。[原始论文](https://doi.org/10.1029/2001GC000252) · [地理数据](https://github.com/fraxen/tectonicplates) · [ODC-By 1.0](https://opendatacommons.org/licenses/by/1-0/) |
| `atlas/elevation_i16.bin`、`atlas/world_heights_i16.bin` | 原始高程为 Matplotlib Basemap 示例中的全球 ETOPO 20′ 网格。项目将其重采样为区域与全球高程。随文件保留 Basemap 的 MIT 声明。[示例数据](https://github.com/matplotlib/basemap/tree/develop/doc/examples) · [随附许可](atlas/Basemap-examples-LICENSE.txt) |
| `atlas/surface_color.jpg`、`atlas/world_surface.jpg` | 基于 Basemap 分发的 `bmng.jpg` 裁切或缩放。影像署名 **NASA Earth Observatory**，制作人 Reto Stöckli。分发此底图时保留来源署名和 basemap-data 的 MIT 声明。[NASA 数据与署名](https://science.nasa.gov/earth/earth-observatory/blue-marble-next-generation/) · [Basemap 数据包说明](https://github.com/matplotlib/basemap/blob/develop/data/basemap_data/README.md) · [随附许可](atlas/Basemap-LICENSE.txt) |
| `atlas/coasts_and_rivers.png`、`atlas/hydro.bin` | 依据 Natural Earth 1:50m 海陆、湖泊、河流中心线裁切和栅格化。该数据属于公共领域，可修改并再分发。Made with Natural Earth. [使用条款](https://www.naturalearthdata.com/about/terms-of-use/) · [图层与采样说明](atlas/地貌数据说明.txt) |
| `aerial_grass_rock.jpg`、`brown_mud.jpg`、`brown_mud_dry.jpg`、`brown_planks_03.jpg`、`day_sky.hdr` | 地面、木板贴图及天空 HDRI 来自 Poly Haven。CC0 1.0 允许修改、商业使用和再分发。[逐项下载页](atlas/surfaces/来源.txt) · [Poly Haven 许可](https://polyhaven.com/license) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `atlas/surfaces/moon_lroc.jpg` | NASA's Scientific Visualization Studio，Ernie Wright。CGI Moon Kit 月球反照率纹理，来自 LRO/LROC 全球月面镶嵌影像。游戏根据太阳方向计算月相。[NASA 素材与署名](https://svs.gsfc.nasa.gov/4720/) |
| `atlas/gbif_occurrences.json` | 由 GBIF 提供的中国区域出现记录，经逐条 CC0 1.0 核验、空间抽样与 1° 网格化。文件保留原始记录键、物种键和数据集键。发布单位及各来源的数据集 DOI 见[生物记录数据说明](atlas/生物记录数据说明.md)。[GBIF 记录级许可](https://data-blog.gbif.org/post/gbif-occurrence-license-processing/) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `atlas/surfaces/hyg_stars.png` | David Nash / Astronomy Nexus，HYG v4.0 恒星数据库，综合 Hipparcos、耶鲁亮星星表和 Gliese 邻近恒星星表。取 J2000 赤经、赤纬、视星等与 B−V 色指数，排除太阳，筛选视星等 ≤ 6.0 的 5,070 条记录，用 `tools/bake_stars.gd` 绘制亮度和近似色温。此星图衍生素材亦以 CC BY-SA 4.0 许可分发。[上游数据](https://github.com/astronexus/HYG-Database/tree/main/hyg/CURRENT) · [字段及坐标历元](https://github.com/astronexus/HYG-Database/blob/main/hyg/README.md) · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| `atlas/constellation_catalog.gd` | Stellarium 团队的 Modern 星图数据，提取 88 个星座与北斗七星、夏季大三角的连线。用 David Nash / Astronomy Nexus 的 HYG v4.0 将 HIP 编号换成 J2000 赤经、赤纬，并添加中文名称。衍生数据以 CC BY-SA 4.0 分发。[连线来源](https://github.com/Stellarium/stellarium/blob/abafd24e5affc1f318775e52231d19e784ce1ed1/skycultures/modern/index.json) · [Stellarium 作者与许可](https://github.com/Stellarium/stellarium/blob/abafd24e5affc1f318775e52231d19e784ce1ed1/skycultures/modern/description.md#license) · [HYG 星表](https://github.com/astronexus/HYG-Database/tree/main/hyg/CURRENT) · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) |
| `luoyang/` 下的 JPG 和 HDR | Poly Haven 的 [石路及其法线、粗糙度和高度](https://polyhaven.com/a/cobblestone_pavement)、[木材](https://polyhaven.com/a/rough_wood)、[灰泥](https://polyhaven.com/a/clay_plaster)、[屋瓦](https://polyhaven.com/a/grey_roof_tiles)、[砖墙](https://polyhaven.com/a/castle_brick_01)、[树皮](https://polyhaven.com/a/bark_willow)、[粗麻布](https://polyhaven.com/a/rough_linen)、[四叶提花](https://polyhaven.com/a/quatrefoil_jacquard_fabric)、[茅草屋顶](https://polyhaven.com/a/thatch_roof_angled) 和 [黄昏天空](https://polyhaven.com/a/qwantani_sunset_puresky)。[CC0 1.0](https://polyhaven.com/license)。街景另复用项目内的 `atlas/oak_bough.png`。招牌运行时使用系统字体。 |
| `tools/people_source/`、`luoyang/people.glb` 及 `luoyang/` 下的 PNG | 人体基础网格、体貌变形数据来自 [MakeHuman 数据目录](https://github.com/makehumancommunity/makehuman/tree/master/makehuman/data)。眼、眉、睫毛、头发、皮肤等来自 [MakeHuman 系统资产包](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html)。使用其 [CC0 核心资产](https://static.makehumancommunity.org/about/license.html)，保留源文件内的署名和许可注记。生成脚本按顶点权重调整面部和发型，另行构建服饰、手足和配件。 |
| `docs/references/Tanks-of-Freedom-master/assets/terrain/` 下的四张 PNG | 战术素材预览使用 P1X 游戏《Tanks of Freedom》中的夏季山林、秋季地块、水面与云影。Copyright (c) 2015 P1X。上游将图形以 MIT 授权，分发这些图或其重要部分时须随附原版权和许可声明。[预览](docs/references/战术地图素材预览.html) · [随附许可](docs/references/Tanks-of-Freedom-master/LICENSE.md) · [原项目](https://github.com/w84death/Tanks-of-Freedom) |

Godot 编辑器和导出模板由使用者安装。发布带引擎的可执行游戏时，按引擎版本附上 Godot 的 MIT 声明与随附库的版权信息。[Godot 许可](https://godotengine.org/license/) · [发布游戏时的署名说明](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)

地球地名菜单中的七大洲面积采用含所属岛屿的约数，参考清华大学出版社《国际货物运输与保险》的七大洲地理概况。[教材节选](https://www.tup.tsinghua.edu.cn/upload/books/yz/069538-01.pdf)

## 本项目制作的素材

步行、骑乘和街市环境声全部由 `atlas/weather_synthesis.gd` 即时合成，包括脚步、衣料摩擦、蹄声、市集嘈杂和夜里虫鸣。它们与原来的风声、雨声、雷声一样，是本仓库代码生成的 PCM，没有下载或拆包任何商业游戏配乐或录音。许可随本项目 MIT 源码一并提供。

布市静帧、苎麻织物、夯土、栎树叶簇和居民面部材质使用 ImageGen 为游戏生成。素材清单列在 `art/资源台账.txt` 与 `atlas/surfaces/来源.txt`。

江岸、会战、三人立绘由本项目生成，分别位于 `art/river.png`、`art/battle.png`、`art/people.png`。文档里的村集和洛阳两张 JPG 为本项目的实机截图。复用包含外部地图、贴图的画面时，可按上表查到各图层的作者与条款。[场景与人物台账](art/资源台账.txt) · [截图说明](docs/世界建设与玩法落地方案.md)

树叶和草花图集由程序绘制。图集的四个格子依次为阔叶、针叶、草丛、开花草丛。两张独立枝叶纹理分别为栎树和垂柳。要制作新纹理，可从仓库根目录在 Windows PowerShell 中运行以下命令。输出目录含三张透明 PNG，可先预览再复制到 `atlas/`。

```powershell
New-Item -ItemType Directory -Path foliage-output -Force | Out-Null
node tools/foliage/generate-sprigs.cjs foliage-output
./tools/foliage/generate-branches.ps1 -OutputDirectory foliage-output
```

图集程序使用 Node.js 内置模块。枝叶程序使用 Windows 的 System.Drawing。运行游戏直接读取仓库里的 PNG。
