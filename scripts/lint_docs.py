"""Check Markdown links and anchors, and duplicate open-question IDs. Usage: python lint_docs.py <folder>"""
import pathlib, re, sys

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '.')
skip = {'reference', 'templates', 'node_modules', '.git'}

def anchors(text):
    return {re.sub(r'[^\w\- ]', '', h.lower()).strip().replace(' ', '-') for h in re.findall(r'^#+ (.+)$', text, re.M)}

errors, ids = [], {}
for md in root.rglob('*.md'):
    if skip & set(md.relative_to(root).parts):
        continue
    text = md.read_text(encoding='utf-8', errors='replace')
    for link in re.findall(r'\]\(([^)\s]+)\)', text):
        if re.match(r'(https?|mailto):', link):
            continue
        file, _, anchor = link.partition('#')
        target = md.parent / file if file else md
        if not target.exists():
            errors.append(f'{md}: broken link {link}')
        elif anchor and target.suffix == '.md' and anchor not in anchors(target.read_text(encoding='utf-8', errors='replace')):
            errors.append(f'{md}: missing anchor {link}')
    for oq in re.findall(r'^## (OQ-\d+)', text, re.M):
        ids.setdefault(oq, []).append(str(md))

errors += [f'duplicate {k}: {", ".join(v)}' for k, v in ids.items() if len(v) > 1]
print('\n'.join(errors) or 'OK')
sys.exit(1 if errors else 0)
