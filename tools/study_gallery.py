"""Rebuild the local day log from paired, numbered Godot recordings and stills."""
from html import escape
from pathlib import Path
import re

base = Path(__file__).resolve().parents[1] / "docs" / "世界实机" / "全天开发"
clips = [p for p in base.glob('*.mp4') if re.match(r"^\d+-", p.name)]
clips.sort(key=lambda p: int(p.stem.split("-", 1)[0]), reverse=True)
cards=[]
for clip in clips:
    number, label = clip.stem.split("-", 1)
    still = clip.with_suffix(".png")
    poster = f' poster="{escape(still.name)}"' if still.exists() else ''
    frame_link = f'　<a href="{escape(still.name)}">原尺寸截帧 ↗</a>' if poster else ''
    cards.append(f'''<article><h2><span>{number}</span>{escape(label)}</h2>
    <video controls muted playsinline loop preload="none"{poster} src="{escape(clip.name)}"></video>
    <a href="{escape(clip.name)}">查看原片 ↗</a>{frame_link}</article>''')
if (base / '13-各地/index.html').is_file():
    index=sum(int(clip.stem.split('-',1)[0])>13 for clip in clips)
    cards.insert(index, '<article><h2><span>13</span>三十地街景</h2><a href="13-各地/index.html"><img alt="洛阳街景" style="width:100%;display:block;margin:12px 0;border-radius:5px" src="13-各地/洛阳.jpg">按聚落等级查看 30 张实机截图 ↗</a></article>')
if not cards:
    raise SystemExit("No numbered recordings")
page = '''<!doctype html>
<html lang="zh-CN">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>汉末世家 · 一日实录</title>
<style>
*{box-sizing:border-box}body{background:#101715;color:#eee8db;margin:0 auto;width:min(1400px,93vw);font:16px/1.6 system-ui,sans-serif}
header{display:flex;justify-content:space-between;align-items:baseline;flex-wrap:wrap;border-bottom:1px solid #49534c;padding:32px 0 20px}
h1,h2{font:500 30px/1.5 "Songti SC",serif;margin:0;letter-spacing:.12em}
h2{font-size:24px}span,a{color:#e4bc7d;font-size:14px;text-decoration:none}span{margin-right:18px;font-family:monospace}
a:hover{text-decoration:underline}p{color:#c2c6b8;font-size:14px;margin:13px 0 24px}
main{display:grid;gap:32px 24px;grid-template-columns:repeat(auto-fit,minmax(min(460px,100%),1fr));margin-bottom:48px}
video{width:100%;aspect-ratio:1200/760;background:#090d0b;display:block;border-radius:5px;margin:12px 0;object-fit:contain}
nav{display:flex;flex-wrap:wrap;gap:10px 24px;margin-bottom:24px}
nav a:first-child{font-weight:600;color:#f3dcb5}
</style>
<header><h1>汉末世家　·　一日实录</h1><a href="../index.html">三十地游历 ↗</a></header>
<p>按开发轮次倒序排列。点击播放可以循环观察细节。录像由 Godot 固定步长输出，播放速度不代表实时帧率。</p>
<p>第 4 轮主地图实测　<a href="街景/洛阳.jpg">洛阳</a>　<a href="街景/河津镇.jpg">河津镇</a>　<a href="街景/柳溪村.jpg">柳溪村</a>　<a href="进度.md">开发记录 ↗</a></p>
<main>''' + '\n'.join(cards) + '''</main>
<script>
const clips=[...document.querySelectorAll('video')];
clips.forEach(v=>v.onplay=()=>clips.forEach(o=>{if(o!==v)o.pause()}))
</script></html>'''
if (base / '13-各地/index.html').exists():
    page=page.replace('href="../index.html">三十地游历', 'href="13-各地/index.html">第 13 轮 · 三十地实测')
    page=page.replace('开发记录 ↗</a>', '开发记录 ↗</a>　<a href="../index.html">早期对照 ↗</a>')
movies = []
for first, last, name in [
    (16, 23, "人物实录"), (24, 28, "人物实录"), (29, 33, "田间与集市"),
    (34, 38, "收割与握持"), (39, 43, "秋收与集市"), (44, 48, "衣领、托果与驿路行囊"),
    (49, 53, "柳溪筛谷、牵马与洛阳瓦当"),
    (54, 60, "转腕、袖里、驿路与林绣理梭"),
    (61, 66, "眨眼、发尾、行人借道与门额"),
    (67, 73, "十字街、竹筐与驿路车马"),
    (74, 79, "城门让行、卸担与檐下晚饭"),
    (80, 85, "檐下交谈、扶担运布与巡吏让行"),
    (86, 91, "衣裙、洛阳走跑与驿路错车"),
    (92, 97, "巡吏肩颈、衣襟与午饭握勺"),
    (98, 103, "搭话、赴工、鞋履和市肆脚夫"),
    (104, 109, "膝弯、客馆劳作和案边交谈"),
    (110, 115, "腕部、口型、交谈与长安推窗"),
    (116, 121, "亲手合窗、衣袖、手掌和建业点器"),
    (122, 127, "视线、客馆双窗与肩颈蒙皮"),
]:
    movie = f"人物实录{first}至{last}.mp4"
    if (base / movie).is_file():
        duration = 40 if (first,last)==(67,73) else (last-first+1)*6
        caption = f"连看第 {first} 至 {last} 轮 · {name} 约 {duration} 秒 ↗"
        movies.append(f'<a href="{movie}">{caption}</a>')
for title, movie in [("步态改前与改后","陆安步态对照81.mp4"),("裙摆改前与改后","宋宛裙摆对照83.mp4"),("主角走跑对照","玩家走跑对照87.mp4"),("宋宛肩颈和眼睑对照","宋宛肩颈对照93.mp4"),("布履和路砖接触对照","鞋底铺装对照102.mp4"),("膝弯与脚踝布褶对照","裤褶对照104.mp4"),("腕部蒙皮和肤色对照","腕部蒙皮对照110.mp4"),("按台词变换嘴形","对白口型对照111.mp4"),("成都店堂里的人物和布巾","店堂采光对照112.mp4"),("洛阳袖口下垂与回弹","衣袖对照117.mp4"),("交趾指缝与虎口蒙皮","虎口对照120.mp4"),("陆子明回答时的视线","眼神对照122.mp4"),("束发与盘髻","束发对照123.mp4"),("邯郸两面窗，同一班次","邯郸双窗124.mp4"),("邯郸两人先后开窗","先后开窗125.mp4"),("抬臂时的肩袖连接","袖根对照126.mp4"),("建业低头时的后颈蒙皮","后颈对照127.mp4")]:
    if (base / movie).is_file():
        movies.append(f'<a href="{movie}">{title} ↗</a>')
if movies:
    page = page.replace("<main>", '<nav aria-label="实机合辑">' + ''.join(reversed(movies)) + '</nav><main>')
(base / 'index.html').write_text(page,encoding='utf-8')
print('Indexed',len(clips),'clips in',len(cards),'rounds')
