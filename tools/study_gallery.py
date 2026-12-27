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
    cards.append(f'''<article><h2><span>{number}</span>{escape(label)}</h2>
    <video controls muted playsinline loop preload="none"{poster} src="{escape(clip.name)}"></video>
    <a href="{escape(clip.name)}">查看原片 ↗</a></article>''')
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
if (base / '人物实录16至23.mp4').is_file():
    page=page.replace('<main>', '<p><a href="人物实录16至23.mp4">连看第 16 至 23 轮 · 人物实录 48 秒 ↗</a></p><main>')
if (base / '人物实录24至28.mp4').is_file():
    page=page.replace('<main>', '<p><a href="人物实录24至28.mp4">连看第 24 至 28 轮 · 人物实录 30 秒 ↗</a></p><main>')
if (base / '人物实录29至33.mp4').is_file():
    page=page.replace('<main>', '<p><a href="人物实录29至33.mp4">连看第 29 至 33 轮 · 田间与集市 30 秒 ↗</a></p><main>')
(base / 'index.html').write_text(page,encoding='utf-8')
print('Indexed',len(clips),'clips in',len(cards),'rounds')
