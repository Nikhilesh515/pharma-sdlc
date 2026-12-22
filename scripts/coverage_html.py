"""Render Test-Case-Coverage.md to a filterable HTML page. Usage: python coverage_html.py <in.md> <out.html>"""
import html, re, sys

src, dst = sys.argv[1], sys.argv[2]
lines = open(src, encoding='utf-8').read().splitlines()

def inline(t):
    t = html.escape(t.replace('\\|', '|'), quote=False)
    t = re.sub(r'`([^`]+)`', r'<code>\1</code>', t)
    t = re.sub(r'\*\*(.+?)\*\*', r'<strong>\1</strong>', t)
    return t

def cells(row):
    row = row.strip()
    if row.startswith('|'): row = row[1:]
    if row.endswith('|'): row = row[:-1]
    return [c.strip() for c in re.split(r'(?<!\\)\|', row)]

def vclass(v):
    u = v.upper()
    for k in ('FAIL', 'BY-DESIGN', 'PASS-WITH-NOTE', 'OBS', 'NOTE', 'BLOCKED', 'PASS'):
        if u.startswith(k): return k.lower()
    if 'NOT COVERED' in u: return 'fail'
    if 'PARTIAL' in u: return 'obs'
    if 'COVERED' in u: return 'pass'
    return ''

out, toc, i, sec_open, grp_open = [], [], 0, False, False
counter = 0
while i < len(lines):
    ln = lines[i]
    m = re.match(r'^(#{1,4}) (.*)', ln)
    if m:
        lvl, text = len(m.group(1)), m.group(2)
        counter += 1
        hid = f'h{counter}'
        if lvl == 1:
            out.append(f'<h1>{inline(text)}</h1>')
        elif lvl == 2:
            if grp_open: out.append('</details>'); grp_open = False
            if sec_open: out.append('</section>')
            out.append(f'<section class="sec"><h2 id="{hid}">{inline(text)}</h2>'); sec_open = True
            toc.append((2, hid, text))
        elif lvl == 3:
            if grp_open: out.append('</details>'); grp_open = False
            out.append(f'<h3 id="{hid}">{inline(text)}</h3>')
            toc.append((3, hid, text))
        else:
            if grp_open: out.append('</details>')
            out.append(f'<details class="grp" open><summary id="{hid}">{inline(text)}<span class="cnt"></span></summary>'); grp_open = True
        i += 1; continue
    if ln.startswith('|'):
        tbl = []
        while i < len(lines) and lines[i].startswith('|'):
            tbl.append(lines[i]); i += 1
        head = cells(tbl[0]); body = [cells(r) for r in tbl[2:]]
        vi = next((k for k, h in enumerate(head) if h.lower() in ('verdict', 'covered?')), None)
        is_case = vi is not None and head[0].lower() in ('id', 'suite', 'defect')
        out.append(f'<div class="tw"><table class="{"cases" if is_case else "plain"}"><thead><tr>' +
                   ''.join(f'<th>{inline(h)}</th>' for h in head) + '</tr></thead><tbody>')
        for r in body:
            cls = vclass(re.sub(r'\*', '', r[vi])) if vi is not None and vi < len(r) else ''
            tds = []
            for k, c in enumerate(r):
                if k == vi and cls:
                    tds.append(f'<td><span class="b {cls}">{inline(c)}</span></td>')
                elif k == 0 and is_case:
                    tds.append(f'<td class="id">{inline(c)}</td>')
                else:
                    tds.append(f'<td>{inline(c)}</td>')
            out.append(f'<tr data-v="{cls}">' + ''.join(tds) + '</tr>')
        out.append('</tbody></table></div>')
        continue
    if ln.startswith('- '):
        out.append('<ul>')
        while i < len(lines) and (lines[i].startswith('- ') or lines[i].startswith('  ')):
            if lines[i].startswith('- '): out.append(f'<li>{inline(lines[i][2:])}</li>')
            else: out[-1] = out[-1][:-5] + ' ' + inline(lines[i].strip()) + '</li>'
            i += 1
        out.append('</ul>'); continue
    if re.match(r'^\d+\. ', ln):
        out.append('<ol>')
        while i < len(lines) and re.match(r'^\d+\. ', lines[i]):
            out.append(f'<li>{inline(re.sub(r"^\d+\. ", "", lines[i]))}</li>'); i += 1
        out.append('</ol>'); continue
    if ln.strip() == '---':
        i += 1; continue
    if ln.strip():
        out.append(f'<p>{inline(ln)}</p>')
    i += 1
if grp_open: out.append('</details>')
if sec_open: out.append('</section>')

title = re.sub(r'^# ', '', lines[0])
nav = ''.join(f'<a class="l{l}" href="#{h}">{html.escape(t)}</a>' for l, h, t in toc)
page = f'''<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{html.escape(title)}</title><style>
:root{{--bg:#fff;--fg:#1d2330;--mut:#5b6474;--bd:#dde2ea;--card:#f6f8fb;--acc:#2f6fdb;
--pass:#1f8a4c;--passbg:#e3f5ea;--fail:#c62828;--failbg:#fde7e7;--obs:#a35f00;--obsbg:#fff1d6;--note:#3b5bab;--notebg:#e6ecfa;--bd2:#6d4bb5;--bd2bg:#efe8fb}}
[data-theme=dark]{{--bg:#12151c;--fg:#e4e8ef;--mut:#9aa3b2;--bd:#2c3340;--card:#1a1f29;--acc:#6ea0ff;
--pass:#5fd394;--passbg:#163626;--fail:#ff7b7b;--failbg:#3d1b1b;--obs:#f2b450;--obsbg:#3a2c12;--note:#9db4ff;--notebg:#1d2742;--bd2:#c4a8ff;--bd2bg:#2c2242}}
*{{box-sizing:border-box}}body{{margin:0;font:14px/1.5 system-ui,Segoe UI,sans-serif;background:var(--bg);color:var(--fg)}}
nav{{position:fixed;top:0;left:0;bottom:0;width:270px;overflow:auto;padding:16px;border-right:1px solid var(--bd);background:var(--card)}}
nav a{{display:block;color:var(--fg);text-decoration:none;padding:2px 0;font-size:13px}}nav a.l3{{padding-left:14px;color:var(--mut)}}nav a:hover{{color:var(--acc)}}
main{{margin-left:270px;padding:0 28px 60px;max-width:1500px}}
.bar{{position:sticky;top:0;z-index:5;background:var(--bg);padding:12px 0;border-bottom:1px solid var(--bd);display:flex;gap:8px;flex-wrap:wrap;align-items:center}}
.bar input{{flex:1;min-width:220px;padding:7px 10px;border:1px solid var(--bd);border-radius:6px;background:var(--card);color:var(--fg)}}
.bar button{{padding:6px 10px;border:1px solid var(--bd);border-radius:6px;background:var(--card);color:var(--fg);cursor:pointer}}
.bar button.on{{border-color:var(--acc);color:var(--acc);font-weight:600}}#shown{{color:var(--mut);font-size:12px}}
h1{{font-size:22px;margin:18px 0 6px}}h2{{font-size:19px;margin:28px 0 8px;padding-top:8px;border-top:2px solid var(--bd)}}h3{{font-size:16px;margin:20px 0 6px}}
details.grp{{margin:8px 0;border:1px solid var(--bd);border-radius:8px;background:var(--card)}}
details.grp summary{{cursor:pointer;padding:8px 12px;font-weight:600}}.cnt{{color:var(--mut);font-weight:400;margin-left:8px;font-size:12px}}
.tw{{overflow-x:auto;margin:6px 0 12px}}details .tw{{margin:0 8px 10px}}
table{{border-collapse:collapse;width:100%;background:var(--bg)}}th,td{{border:1px solid var(--bd);padding:5px 8px;vertical-align:top;text-align:left}}
th{{background:var(--card);position:sticky;top:0}}td.id{{white-space:nowrap;font-family:Consolas,monospace;font-size:12.5px}}
code{{font-family:Consolas,monospace;font-size:12.5px;background:var(--card);padding:0 3px;border-radius:3px}}
.b{{display:inline-block;padding:1px 7px;border-radius:10px;font-size:12px;font-weight:600;white-space:nowrap}}
.pass{{color:var(--pass);background:var(--passbg)}}.fail{{color:var(--fail);background:var(--failbg)}}.obs{{color:var(--obs);background:var(--obsbg)}}
.note,.pass-with-note{{color:var(--note);background:var(--notebg)}}.by-design{{color:var(--bd2);background:var(--bd2bg)}}.blocked{{color:var(--mut);background:var(--card)}}
.hide{{display:none}}@media(max-width:900px){{nav{{display:none}}main{{margin-left:0}}}}
</style></head><body><nav><strong>Contents</strong>{nav}</nav><main>
<div class="bar"><input id="q" placeholder="Search id, screen, message..." autocomplete="off">
<button data-f="" class="on">All</button><button data-f="pass">PASS</button><button data-f="fail">FAIL</button>
<button data-f="obs">OBS</button><button data-f="note">NOTE</button><button data-f="by-design">By-design</button>
<button id="tg">Collapse all</button><button id="th">Dark / light</button><span id="shown"></span></div>
{''.join(out)}
</main><script>
const root=document.documentElement;root.dataset.theme=localStorage.getItem('covtheme')||(matchMedia('(prefers-color-scheme: dark)').matches?'dark':'light');
document.getElementById('th').onclick=()=>{{root.dataset.theme=root.dataset.theme==='dark'?'light':'dark';localStorage.setItem('covtheme',root.dataset.theme)}};
let f='';const q=document.getElementById('q');
function apply(){{const s=q.value.trim().toLowerCase();let n=0,t=0;
document.querySelectorAll('table.cases').forEach(tb=>{{let vis=0;tb.querySelectorAll('tbody tr').forEach(r=>{{t++;
const v=r.dataset.v||'';const okF=!f||v===f||(f==='note'&&v==='pass-with-note');const ok=okF&&(!s||r.textContent.toLowerCase().includes(s));
r.classList.toggle('hide',!ok);if(ok){{vis++;n++}}}});
tb.closest('.tw').classList.toggle('hide',vis===0&&(s||f));const d=tb.closest('details');if(d){{d.classList.toggle('hide',vis===0&&(s||f));
const c=d.querySelector('.cnt');if(c)c.textContent=`(${{vis}} shown)`;if((s||f)&&vis)d.open=true}}}});
document.getElementById('shown').textContent=`${{n}} of ${{t}} rows`}}
q.oninput=apply;document.querySelectorAll('.bar button[data-f]').forEach(b=>b.onclick=()=>{{f=b.dataset.f;
document.querySelectorAll('.bar button[data-f]').forEach(x=>x.classList.toggle('on',x===b));apply()}});
document.getElementById('tg').onclick=e=>{{const open=e.target.textContent.startsWith('Expand');document.querySelectorAll('details.grp').forEach(d=>d.open=open);
e.target.textContent=open?'Collapse all':'Expand all'}};apply();
</script></body></html>'''
open(dst, 'w', encoding='utf-8').write(page)
print('written', dst, 'rows', sum(1 for o in out if o.startswith('<tr')))
