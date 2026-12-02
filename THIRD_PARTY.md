# 素材来源与再分发

复用本项目时，保留所用资源对应的署名与许可文本。游戏中的现代地貌、卫星地表和水系各有独立来源，下表给出它们在仓库中的文件名。

| 文件 | 来源、加工与分发条件 |
| --- | --- |
| `atlas/elevation_i16.bin`、`atlas/world_heights_i16.bin` | 原始高程为 Matplotlib Basemap 示例中的全球 ETOPO 20′ 网格。项目将其重采样为区域与全球高程。随文件保留 Basemap 的 MIT 声明。[示例数据](https://github.com/matplotlib/basemap/tree/develop/doc/examples) · [随附许可](atlas/Basemap-examples-LICENSE.txt) |
| `atlas/surface_color.jpg`、`atlas/world_surface.jpg` | 基于 Basemap 分发的 `bmng.jpg` 裁切或缩放。影像署名 **NASA Earth Observatory**，制作人 Reto Stöckli。分发此底图时保留来源署名和 basemap-data 的 MIT 声明。[NASA 数据与署名](https://science.nasa.gov/earth/earth-observatory/blue-marble-next-generation/) · [Basemap 数据包说明](https://github.com/matplotlib/basemap/blob/develop/data/basemap_data/README.md) · [随附许可](atlas/Basemap-LICENSE.txt) |
| `atlas/coasts_and_rivers.png`、`atlas/hydro.bin` | 依据 Natural Earth 1:50m 海陆、湖泊、河流中心线裁切和栅格化。该数据属于公共领域，可修改并再分发。Made with Natural Earth. [使用条款](https://www.naturalearthdata.com/about/terms-of-use/) · [图层与采样说明](atlas/地貌数据说明.txt) |
| `atlas/surfaces/` 下的四张 JPG 和 `day_sky.hdr` | 地面、木板贴图及天空 HDRI 来自 Poly Haven。CC0 1.0 允许修改、商业使用和再分发。[逐项下载页](atlas/surfaces/来源.txt) · [Poly Haven 许可](https://polyhaven.com/license) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| `docs/references/Tanks-of-Freedom-master/assets/terrain/` 下的四张 PNG | 战术素材预览使用 P1X 游戏《Tanks of Freedom》中的夏季山林、秋季地块、水面与云影。Copyright (c) 2015 P1X。上游将图形以 MIT 授权，分发这些图或其重要部分时须随附原版权和许可声明。[预览](docs/references/战术地图素材预览.html) · [随附许可](docs/references/Tanks-of-Freedom-master/LICENSE.md) · [原项目](https://github.com/w84death/Tanks-of-Freedom) |

Godot 编辑器和导出模板由使用者安装。发布带引擎的可执行游戏时，按引擎版本附上 Godot 的 MIT 声明与随附库的版权信息。[Godot 许可](https://godotengine.org/license/) · [发布游戏时的署名说明](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)

## 本项目制作的素材

江岸、会战、三人立绘由本项目生成，分别位于 `art/river.png`、`art/battle.png`、`art/people.png`。文档里的村集和洛阳两张 JPG 为本项目的实机截图。复用包含外部地图、贴图的画面时，可按上表查到各图层的作者与条款。[场景与人物台账](art/资源台账.txt) · [截图说明](docs/世界建设与玩法落地方案.md)

树叶和草花图集由程序绘制。图集的四个格子依次为阔叶、针叶、草丛、开花草丛。两张独立枝叶纹理分别为栎树和垂柳。要制作新纹理，可从仓库根目录在 Windows PowerShell 中运行以下命令。输出目录含三张透明 PNG，可先预览再复制到 `atlas/`。

```powershell
New-Item -ItemType Directory -Path foliage-output -Force | Out-Null
node tools/foliage/generate-sprigs.cjs foliage-output
./tools/foliage/generate-branches.ps1 -OutputDirectory foliage-output
```

图集程序使用 Node.js 内置模块。枝叶程序使用 Windows 的 System.Drawing。运行游戏直接读取仓库里的 PNG。
