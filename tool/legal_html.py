"""Builds terms.html and privacy.html for the website from assets/legal/*.md.

Usage: python3 tool/legal_html.py build/web
Reads the support email and date from lib/config.dart, so the app and the site match.
"""
import html
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
config = (root / 'lib/config.dart').read_text()


def const(name):
    return re.search(rf"static const {name} = '([^']*)'", config).group(1)


values = {'{{SUPPORT_EMAIL}}': const('supportEmail'), '{{UPDATED}}': const('legalUpdated')}


def inline(text):
    text = html.escape(text)
    text = re.sub(r'\*\*(.+?)\*\*', r'<strong>\1</strong>', text)
    return re.sub(r'([\w.+-]+@[\w-]+(?:\.[\w-]+)+)', r'<a href="mailto:\1">\1</a>', text)


def render(source):
    for k, v in values.items():
        source = source.replace(k, v)
    out, para, in_list, title = [], [], False, 'Shiriki'

    def flush():
        nonlocal para
        if para:
            out.append(f'<p>{inline(" ".join(para))}</p>')
            para = []

    def close_list():
        nonlocal in_list
        if in_list:
            out.append('</ul>')
            in_list = False

    for raw in source.splitlines():
        line = raw.strip()
        if not line:
            flush()
            continue
        if line.startswith('- '):
            flush()
            if not in_list:
                out.append('<ul>')
                in_list = True
            out.append(f'<li>{inline(line[2:])}</li>')
            continue
        close_list()
        if line.startswith('## '):
            flush()
            out.append(f'<h2>{inline(line[3:])}</h2>')
        elif line.startswith('# '):
            flush()
            title = line[2:]
            out.append(f'<h1>{inline(title)}</h1>')
        else:
            para.append(line)
    flush()
    close_list()
    return title, '\n'.join(out)


PAGE = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} | Shiriki</title>
<style>
  body {{ margin: 0; background: #F7F5EF; color: #1d1f1c; font: 17px/1.6 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; }}
  main {{ max-width: 680px; margin: 0 auto; padding: 32px 20px 64px; }}
  .brand {{ color: #24584A; font-weight: 800; font-size: 22px; text-decoration: none; }}
  h1 {{ font-size: 30px; line-height: 1.2; margin: 28px 0 4px; }}
  h2 {{ font-size: 19px; margin: 32px 0 8px; }}
  a {{ color: #24584A; }}
  li {{ margin-bottom: 6px; }}
  nav {{ margin-top: 48px; font-size: 15px; }}
</style>
</head>
<body>
<main>
<a class="brand" href="/">Shiriki</a>
{body}
<nav><a href="/terms.html">Terms of use</a> &middot; <a href="/privacy.html">Privacy policy</a></nav>
</main>
</body>
</html>
"""

if __name__ == '__main__':
    out_dir = Path(sys.argv[1] if len(sys.argv) > 1 else 'build/web')
    out_dir.mkdir(parents=True, exist_ok=True)
    for name in ('terms', 'privacy'):
        title, body = render((root / f'assets/legal/{name}.md').read_text())
        (out_dir / f'{name}.html').write_text(PAGE.format(title=html.escape(title), body=body))
        print(f'Wrote {out_dir / name}.html')
