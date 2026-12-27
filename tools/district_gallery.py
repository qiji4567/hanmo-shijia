"""Publish a gallery only when every district entry and return succeeded."""
import re
from html import escape
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[1]
folder = root / 'docs/世界实机/全天开发/13-各地'
catalog = (root / 'atlas/settlement_catalog.gd').read_text()
ranks = dict(zip(re.search(r'enum Rank \{ (.+?) \}',catalog)[1].split(', '),
                 re.findall(r'"([^"]+)"', re.search(r'const LABELS = (.+)',catalog)[1])))
places = re.findall(r'\["([^"]+)",[\d.,]+Rank\.(\w+)\]',catalog)
report = Path(sys.argv[1]).read_text()
assert len(places)==30 and 'PASS live districts 30' in report and 'ERROR' not in report
cells = []
counts = []
for i, (place, rank) in enumerate(places):
    assert (folder / (place + '.jpg')).stat().st_size > 20000
    m = re.search(fr'^ACTIVE {i} {place} near (\d+) meshes',report,re.M)
    assert m and int(m[1]) > 0
    counts.append(int(m[1]))
    label = escape(ranks[rank])
    name = escape(place)
    cells.append(f'''<a class="place" data-rank="{label}" href="{name}.jpg">
    <img loading="lazy" width="1200" height="760" src="{name}.jpg" alt="{name}实机街景">
    <div><small>{label}</small><strong>{name}</strong><span>近景人物 {m[1]} 人</span></div></a>''')
nav = ''.join(f'<button>{name}</button>' for name in ['全部',*reversed(list(ranks.values()))])
html='''<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>汉末世家 · 三十地街景</title>
<style>
*{box-sizing:border-box}body{max-width:1500px;margin:32px auto;padding:0 4vw;background:#101715;color:#efe8dc;font:16px/1.6 system-ui,sans-serif}
header,nav,div{display:flex;align-items:center;gap:14px}header{justify-content:space-between;border-bottom:1px solid #49534c;padding-bottom:1em}
nav{flex-wrap:wrap;gap:9px;margin:24px 0}a,small{color:#dcb678;text-decoration:none}
h1,strong{font:500 28px/1.5 "Songti SC",serif;letter-spacing:3px;margin:0}strong{font-size:21px;color:#f4ebda}
p,span{color:#b7beb5;font-size:14px}span{margin-left:auto}
button{font:inherit;border:1px solid #49534c;background:transparent;border-radius:5px;padding:5px 16px;color:inherit;cursor:pointer}
button[aria-pressed=true],button:hover{color:#101715;background:#dcb678}
main{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(386px,100%),1fr));gap:26px 20px}
img{width:100%;height:auto;border-radius:5px}a:hover img{outline:2px solid #dcb678}
</style><header><h1>汉末世家　·　三十地街景</h1><a href="../index.html">返回动作实录</a></header>
<p>第 13 轮　从主地图依次进入聚落，步行取景后返回。近景人数统计已启用 39 骨人物的角色，包含镜头侧后方的人物。点击图片查看原图。</p>
<nav>'''+nav+'''</nav><main>'''+''.join(cells)+'''</main><script>
const buttons=[...document.querySelectorAll('button')];
buttons.forEach((button,i)=>button.onclick=()=>{
 buttons.forEach(b=>b.setAttribute('aria-pressed',String(b===button)));
 document.querySelectorAll('.place').forEach(a=>a.hidden=i!==0&&a.dataset.rank!==button.textContent)
});buttons[0].click()
</script></html>'''
(folder/'index.html').write_text(html, encoding='utf-8')
print('Districts',len(cells),'active instances',sum(counts),'range',min(counts),max(counts))
