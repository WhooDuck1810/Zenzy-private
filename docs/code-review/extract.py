"""Extracts, for every source file, its header comment and the symbols (classes, functions, methods) with the
comment written right above each one. Output: JSON used by build_pdf.py."""
import json, os, re, subprocess, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
files = subprocess.check_output(['git', 'ls-files'], cwd=ROOT, text=True, encoding='utf-8').splitlines()
SRC = [f for f in files if (f.startswith('zenzy_backend/src/') or f.startswith('zenzy_backend/scripts/') or f.startswith('zenzy_backend/test/')
       or f.startswith('zenzy_frontend/lib/') or f.startswith('zenzy_frontend/test/') or f in ('zenzy_backend/admin/app.js',)) and f.endswith(('.ts', '.dart', '.js'))]
TS_SYM = re.compile(r'^(\s*)(export\s+)?(default\s+)?(abstract\s+)?(async\s+)?(class|interface|enum|type|function)\s+(\w+)|^(\s{2})(public\s+|private\s+|protected\s+|static\s+)*(async\s+)?(get\s+)?(\w+)\s*\([^;]*\)\s*(:\s*[^={]+)?\s*\{\s*$|^export\s+const\s+(\w+)\s*=')
DART_SYM = re.compile(r'^(\s*)(abstract\s+|final\s+|sealed\s+|base\s+)*(class|mixin|enum|extension)\s+(\w+)|^(\s{0,2})(static\s+)?(Future<[^>]*>|Future|void|bool|int|String|double|Widget|Stream<[^>]*>|List<[^>]*>|Map<[^>]*>|[A-Z]\w*\??|\(.*?\))\s+(get\s+)?(\w+)\s*(\(|=>|\{)')
SKIP = {'if', 'for', 'while', 'switch', 'catch', 'return', 'constructor', 'else', 'super', 'await', 'new', 'throw'}
def comment_above(lines, i):
    out = []; j = i - 1
    while j >= 0 and lines[j].strip().startswith('@'): j -= 1
    if j >= 0 and lines[j].strip().endswith('*/'):
        while j >= 0:
            out.append(re.sub(r'^\s*(/\*\*?|\*/|\*)\s?', '', lines[j]).strip())
            if '/*' in lines[j]: break
            j -= 1
        out = [x for x in reversed(out) if x]
    else:
        while j >= 0 and lines[j].strip().startswith('//'):
            out.append(lines[j].strip().lstrip('/').strip()); j -= 1
        out = list(reversed(out))
    return ' '.join(out)[:400]
res = {}
for f in SRC:
    text = open(os.path.join(ROOT, f), encoding='utf-8').read()
    lines = text.split('\n'); dart = f.endswith('.dart')
    head = []
    for ln in lines[:12]:
        s = ln.strip()
        if s.startswith(('//', '/*', '*')) and not s.startswith('//ignore'): head.append(re.sub(r'^(/\*\*?|\*/|\*|//+)\s?', '', s).strip())
        elif head: break
    syms = []
    for i, ln in enumerate(lines):
        m = (DART_SYM if dart else TS_SYM).match(ln)
        if not m: continue
        if dart:
            kind, name = (m.group(3), m.group(4)) if m.group(3) else ('method' if ln.startswith('  ') else 'function', m.group(9))
            indent = len(m.group(1) or m.group(5) or '')
        else:
            if m.group(6): kind, name, indent = m.group(6), m.group(7), len(m.group(1))
            elif m.group(12): kind, name, indent = 'method', m.group(12), 2
            else: kind, name, indent = 'const', m.group(14), 0
        if not name or name in SKIP or name.startswith('_') and dart and indent > 0 and False: continue
        syms.append({'kind': kind, 'name': name, 'line': i + 1, 'indent': indent, 'doc': comment_above(lines, i)})
    res[f] = {'lines': len(lines), 'header': ' '.join(h for h in head if h)[:500], 'symbols': syms}
json.dump(res, open(os.path.join(os.path.dirname(__file__), 'symbols.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print(len(res), 'files', sum(len(v['symbols']) for v in res.values()), 'symbols')
