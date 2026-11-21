"""Builds docs/code-review/Zenzy_Code_Review.pdf from the hand-written sections (s0*.html) and an appendix
generated from symbols.json (every source file with its functions and classes).

    python docs/code-review/extract.py      # refresh symbols.json
    python docs/code-review/build_pdf.py    # writes Zenzy_Code_Review.html and the PDF (needs Microsoft Edge)
"""
import html, json, os, re, subprocess, sys, glob

HERE = os.path.dirname(os.path.abspath(__file__))
EDGE = r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
OUT_HTML = os.path.join(HERE, 'Zenzy_Code_Review.html')
OUT_PDF = os.path.join(HERE, 'Zenzy_Code_Review.pdf')

CSS = """
@page { size: A4; margin: 18mm 16mm 18mm 16mm;
  @bottom-center { content: "Zenzy - Review code  |  trang " counter(page); font: 9pt Arial, sans-serif; color: #6B7085; } }
@page :first { @bottom-center { content: none; } }
* { box-sizing: border-box; }
body { font: 10.5pt/1.5 'Segoe UI', Arial, sans-serif; color: #1A1B2F; margin: 0; }
h1 { font-size: 20pt; color: #1A1B2F; border-bottom: 3px solid #FF5C5C; padding-bottom: 4pt; margin: 0 0 10pt; page-break-before: always; }
h2 { font-size: 13.5pt; color: #7C66DC; margin: 16pt 0 6pt; page-break-after: avoid; }
h3 { font-size: 11.5pt; color: #1A1B2F; margin: 12pt 0 4pt; page-break-after: avoid; }
p { margin: 5pt 0; }
code { font: 9pt Consolas, 'Courier New', monospace; background: #EAE8F8; padding: 0 2pt; border-radius: 2pt; }
pre { font: 8.6pt/1.4 Consolas, 'Courier New', monospace; background: #1A1B2F; color: #F8F9FC; padding: 8pt 10pt; border-radius: 6pt; white-space: pre-wrap; word-break: break-word; page-break-inside: avoid; }
table { width: 100%; border-collapse: collapse; margin: 6pt 0 10pt; font-size: 9.6pt; }
th { background: #1A1B2F; color: #fff; text-align: left; padding: 4pt 6pt; }
td { border-bottom: 1px solid #EBEFF5; padding: 4pt 6pt; vertical-align: top; }
tr { page-break-inside: avoid; }
.ana, .ex, .q { border-radius: 6pt; padding: 6pt 9pt; margin: 8pt 0; page-break-inside: avoid; }
.ana { background: #FFF4E5; border-left: 4px solid #F5A524; }
.ex { background: #E4F1EA; border-left: 4px solid #1F9D55; }
.q { background: #F8F9FC; border-left: 4px solid #7C66DC; }
.diagram { text-align: center; margin: 8pt 0; page-break-inside: avoid; }
.diagram svg { width: 100%; height: auto; }
.cover { height: 250mm; display: flex; flex-direction: column; justify-content: center; }
.cover h1 { border: 0; font-size: 34pt; page-break-before: avoid; margin-bottom: 4pt; }
.cover .sub { font-size: 14pt; color: #7C66DC; margin-bottom: 24pt; }
.cover .meta { color: #6B7085; font-size: 10.5pt; line-height: 1.8; }
.toc a { color: #1A1B2F; text-decoration: none; }
.toc li { margin: 2pt 0; }
.toc .l1 { font-weight: 700; margin-top: 6pt; list-style: none; margin-left: -14pt; }
.toc .l2 { margin-left: 8pt; list-style: none; font-size: 9.6pt; color: #6B7085; margin-left: 4pt; }
.app h2 { font-size: 10.5pt; color: #1A1B2F; background: #EAE8F8; padding: 3pt 6pt; margin: 10pt 0 2pt; border-radius: 3pt; page-break-after: avoid; }
.app .purpose { font-size: 8.8pt; color: #6B7085; margin: 0 0 2pt 2pt; }
.app ul { columns: 2; column-gap: 14pt; font-size: 8.2pt; line-height: 1.35; margin: 0 0 4pt; padding-left: 12pt; }
.app li { break-inside: avoid; }
.app li small { color: #6B7085; }
.app h3 { font-size: 12pt; color: #7C66DC; margin: 14pt 0 2pt; page-break-after: avoid; }
"""

SKIP_NAMES = {'build', 'dispose', 'initState', 'createState', 'didUpdateWidget', 'toJson', 'fromJson', '_notify', 'constructor'}

GROUPS = [
    ('Backend: nền tảng và dùng chung (src/common, src/core, bootstrap)', lambda f: f.startswith('zenzy_backend/src/') and (('/core/' in f) or ('/common/' in f) or f.count('/') == 2)),
    ('Backend: module tính năng (auth, users, friends, location, events, shops, posts, chat, notifications, moderation)', lambda f: f.startswith('zenzy_backend/src/')),
    ('Backend: trang admin, script, test', lambda f: f.startswith('zenzy_backend/admin') or f.startswith('zenzy_backend/scripts') or f.startswith('zenzy_backend/test')),
    ('Flutter: khởi động, core, data, services, platform, models', lambda f: re.match(r'zenzy_frontend/lib/(main|app)\.dart|zenzy_frontend/lib/(core|data|services|platform|models)/', f)),
    ('Flutter: giao diện dùng chung (ui/)', lambda f: f.startswith('zenzy_frontend/lib/ui/')),
    ('Flutter: tính năng (features/)', lambda f: f.startswith('zenzy_frontend/lib/features/')),
    ('Flutter: test', lambda f: f.startswith('zenzy_frontend/test/')),
]

def esc(s): return html.escape(s, quote=True)

def clean(t): return re.sub(r'[-=_*]{4,}', ' ', t).strip()

def purpose(v):
    cls = next((s['doc'] for s in v['symbols'] if s['kind'] in ('class', 'mixin', 'enum') and s['doc']), '')
    return clean(v['header'] or cls) or 'Chưa có mô tả trong code; xem danh sách hàm bên dưới.'

def appendix():
    data = json.load(open(os.path.join(HERE, 'symbols.json'), encoding='utf-8'))
    used, out = set(), []
    out.append('<h1 id="phu-luc">Phụ lục A. Danh mục toàn bộ file và hàm</h1><div class="app">')
    out.append('<p>Danh sách này được <b>sinh tự động</b> từ mã nguồn (<code>extract.py</code>): với mỗi file là mục đích (lấy từ comment đầu file hoặc comment của lớp chính) và các lớp, hàm, phương thức kèm số dòng. Để gọn, bỏ qua các hàm lặp đi lặp lại như <code>build</code>, <code>dispose</code>, <code>initState</code>, <code>createState</code>, <code>toJson</code>. Mô tả đi kèm là nguyên văn comment trong code (phần lớn viết bằng tiếng Việt cho Flutter và tiếng Anh cho backend).</p>')
    total_files = total_syms = 0
    for title, pred in GROUPS:
        files = [f for f in sorted(data) if f not in used and pred(f)]
        if not files: continue
        out.append(f'<h3>{esc(title)} ({len(files)} file)</h3>')
        for f in files:
            used.add(f); v = data[f]; total_files += 1
            short = f.replace('zenzy_backend/', 'be/').replace('zenzy_frontend/', 'fe/')
            out.append(f'<h2>{esc(short)} <small>({v["lines"]} dòng)</small></h2><div class="purpose">{esc(purpose(v)[:300])}</div>')
            items = []
            for s in v['symbols']:
                if s['name'] in SKIP_NAMES or s['kind'] in ('type',): continue
                doc = f' <small>{esc(clean(s["doc"])[:140])}</small>' if s['doc'] else ''
                pre = '' if s['indent'] == 0 else '· '
                items.append(f'<li>{pre}<code>{esc(s["name"])}</code> <small>[{s["kind"]}, dòng {s["line"]}]</small>{doc}</li>')
            total_syms += len(items)
            if items: out.append('<ul>' + ''.join(items) + '</ul>')
    out.append(f'<p><i>Tổng cộng {total_files} file, {total_syms} mục được liệt kê.</i></p></div>')
    return '\n'.join(out), total_files, total_syms

def toc(body):
    rows = []
    for m in re.finditer(r'<h([12]) id="([^"]+)">(.*?)</h\1>', body, re.S):
        lvl, id_, text = m.group(1), m.group(2), re.sub(r'<.*?>', '', m.group(3))
        rows.append(f'<li class="l{lvl}"><a href="#{id_}">{text}</a></li>')
    return '<h1 style="page-break-before:always">Mục lục</h1><ul class="toc">' + ''.join(rows) + '</ul>'

def main():
    parts = [open(p, encoding='utf-8').read() for p in sorted(glob.glob(os.path.join(HERE, 's0*.html')))]
    app, nfiles, nsyms = appendix()
    body = '\n'.join(parts) + '\n' + app
    cover = f'''<div class="cover"><h1>Zenzy</h1><div class="sub">Tài liệu review code, dùng để giải thích code khi bảo vệ</div>
<div class="meta">Dự án: ứng dụng Flutter + API NestJS + MongoDB<br>Phạm vi: toàn bộ mã nguồn (backend, app Flutter, test, script, triển khai)<br>
Gồm: tổng quan, khái niệm nền, giải thích từng module, 7 luồng đầu-cuối, test và deploy, 30 câu hỏi bảo vệ, phụ lục {nfiles} file / {nsyms} hàm<br>
Nguồn đối chiếu: Zenzy_Specification (4).pdf, NHAT_KY.md<br><br>
Quy ước: ví dụ gắn nhãn <i>minh hoạ</i> là code mẫu rút gọn; các đoạn khác trích từ code thật.</div></div>'''
    doc = f'<!doctype html><html lang="vi"><head><meta charset="utf-8"><title>Zenzy - Review code</title><style>{CSS}</style></head><body>{cover}{toc(body)}{body}</body></html>'
    open(OUT_HTML, 'w', encoding='utf-8').write(doc)
    print('html', len(doc) // 1024, 'KB;', nfiles, 'files', nsyms, 'symbols')
    if os.path.exists(EDGE):
        url = 'file:///' + OUT_HTML.replace('\\', '/')
        subprocess.run([EDGE, '--headless=new', '--disable-gpu', f'--print-to-pdf={OUT_PDF}', '--no-pdf-header-footer', url], check=True, timeout=240)
        print('pdf', os.path.getsize(OUT_PDF) // 1024, 'KB')
    else:
        print('Edge not found; open the HTML in a browser and print to PDF')

if __name__ == '__main__':
    main()
