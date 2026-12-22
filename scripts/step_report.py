"""Build Step-<n>-Report.html and Step-<n>-Results.md from a step JSON (results.json in the step folder)."""
import html, json, sys, pathlib

step_dir = pathlib.Path(sys.argv[1])
d = json.loads((step_dir / "results.json").read_text(encoding="utf-8"))
rows = d["results"]
cnt = {k: sum(1 for r in rows if r["result"] == k) for k in ("PASS", "FAIL", "KNOWN DEFECT", "BLOCKED", "NOT RUN", "COVERED", "N/A")}
verdict = "PASS" if cnt["FAIL"] == 0 and cnt["BLOCKED"] == 0 else "ISSUES FOUND"

# Markdown
md = [f"# {d['title']}", "", f"**Run:** {d['date']} · **User:** {d['user']} · **Env:** {d['env']}", "",
      f"**Verdict:** {verdict} — " + ", ".join(f"{k} {v}" for k, v in cnt.items() if v), "", d.get("summary", ""), "",
      "| Case | Title | Result | Evidence |", "|---|---|---|---|"]
md += [f"| {r['id']} | {r['title']} | {r['result']} | {r['evidence']} |" for r in rows]
for sec in ("findings", "deferred"):
    if d.get(sec):
        md += ["", f"## {sec.capitalize()}", ""] + [f"- {x}" for x in d[sec]]
(step_dir / f"{step_dir.name.split('-')[0]}-{step_dir.name.split('-')[1]}-Results.md").write_text("\n".join(md) + "\n", encoding="utf-8")

# HTML
badge = {"PASS": "ok", "FAIL": "bad", "KNOWN DEFECT": "warn", "BLOCKED": "bad", "NOT RUN": "mute", "COVERED": "ok", "N/A": "mute"}
e = html.escape
tiles = "".join(f'<div class="tile {badge[k]}"><b>{v}</b><span>{k}</span></div>' for k, v in cnt.items())
trs = "".join(f'<tr><td><code>{e(r["id"])}</code></td><td>{e(r["title"])}</td><td><span class="b {badge[r["result"]]}">{e(r["result"])}</span></td><td>{e(r["evidence"])}</td></tr>' for r in rows)
lists = "".join(f"<h2>{e(s.capitalize())}</h2><ul>" + "".join(f"<li>{e(x)}</li>" for x in d[s]) + "</ul>" for s in ("findings", "deferred") if d.get(s))
page = f"""<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{e(d['short'])}</title><style>
:root{{--bg:#f7f7f5;--fg:#1d1d1b;--mu:#5c5c57;--card:#fff;--ln:#deddd7;--ok:#2e7d32;--bad:#b3261e;--warn:#a65f00;--mute:#6b6b66;--head:#eef1f4}}
@media (prefers-color-scheme:dark){{:root:not([data-theme="light"]){{--bg:#161615;--fg:#e8e7e2;--mu:#a3a29b;--card:#1f1f1d;--ln:#363632;--ok:#81c784;--bad:#ff8a80;--warn:#ffb74d;--mute:#a3a29b;--head:#26292c}}}}
:root[data-theme="dark"]{{--bg:#161615;--fg:#e8e7e2;--mu:#a3a29b;--card:#1f1f1d;--ln:#363632;--ok:#81c784;--bad:#ff8a80;--warn:#ffb74d;--mute:#a3a29b;--head:#26292c}}
body{{background:var(--bg);color:var(--fg);font:15px/1.5 system-ui,Segoe UI,sans-serif;margin:0;padding:24px 16px}}
main{{max-width:1150px;margin:auto;background:var(--card);border:1px solid var(--ln);border-radius:10px;padding:24px}}
.verdict{{padding:12px 16px;border-radius:8px;font-weight:600;border:1px solid var(--ln);color:{'var(--ok)' if verdict=='PASS' else 'var(--warn)'}}}
.tiles{{display:flex;flex-wrap:wrap;gap:10px;margin:16px 0}} .tile{{border:1px solid var(--ln);border-radius:8px;padding:10px 14px;min-width:110px}}
.tile b{{display:block;font-size:24px}} .tile span{{color:var(--mu);font-size:13px}}
.ok{{color:var(--ok)}} .bad{{color:var(--bad)}} .warn{{color:var(--warn)}} .mute{{color:var(--mute)}}
.b{{font-weight:600;font-size:12px;border:1px solid currentColor;border-radius:10px;padding:1px 8px;white-space:nowrap}}
table{{border-collapse:collapse;width:100%;display:block;overflow-x:auto}} th,td{{border:1px solid var(--ln);padding:6px 8px;text-align:left;vertical-align:top}} th{{background:var(--head)}}
code{{font-size:.88em}} .meta{{color:var(--mu)}}</style></head><body><main>
<h1>{e(d['title'])}</h1><p class="meta">Run {e(d['date'])} · User {e(d['user'])} · {e(d['env'])}</p>
<div class="verdict">Verdict: {verdict}</div><div class="tiles">{tiles}</div><p>{e(d.get('summary',''))}</p>
<h2>Results</h2><table><tr><th>Case</th><th>Title</th><th>Result</th><th>Evidence</th></tr>{trs}</table>{lists}
<p class="meta">Evidence files: <code>evidence/</code></p></main></body></html>"""
(step_dir / f"{step_dir.name.split('-')[0]}-{step_dir.name.split('-')[1]}-Report.html").write_text(page, encoding="utf-8")
print(verdict, cnt)
