#!/usr/bin/env python3
"""Blog für twinpanes.com aus Markdown-Dateien erzeugen (nur Standardbibliothek).

Aufruf:
    python3 -I scripts/blog.py ZIELORDNER [--entwuerfe]

ZIELORDNER ist der Website-Ordner, z. B. website/public.
Geschrieben werden dort nur:  blog/  (englische Übersicht, Beiträge, Bilder, feed.xml)
                              de/blog/  (deutsche Übersicht)
Beide Ordner werden vorher geleert. Alles andere bleibt unberührt.

Beiträge: blog/posts/*.md im Repo, Kopf zwischen zwei Zeilen "---":
    title:       Überschrift
    date:        2026-12-10
    lang:        de | en
    slug:        adresse-des-beitrags      (optional, sonst aus dem Dateinamen ohne Datum)
    summary:     ein bis zwei Sätze für Übersicht und Feed
    translation: slug der Übersetzung       (optional, verknüpft beide Fassungen)
    tags:        Thema, anderes Thema       (optional, mit Komma getrennt; je Thema eine Übersichtsseite)
    draft:       true                       (optional, nur mit --entwuerfe erzeugt)
Bilder liegen in blog/img/ und werden im Text als ![Beschreibung](img/datei.webp) eingebunden.

Übersichten sind nach Monaten gegliedert und haben oben Links zu Themen und Monaten.
Themenseiten: blog/tag/<thema>.html (englische Übersicht) und de/blog/tag/<thema>.html (deutsche).

Markdown: Absätze, # bis ###, **fett**, *kursiv*, `Code`, [Link](url), ![Bild](img/…),
Listen mit - oder 1., > Zitat, ```-Codeblöcke, --- als Trennlinie.
"""
import datetime as dt
import html
import json
import re
import shutil
import sys
import unicodedata
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
POSTS = REPO / 'blog' / 'posts'
IMAGES = REPO / 'blog' / 'img'
SITE = 'https://twinpanes.com'

UI = {
    'de': dict(blog='Blog', title='Blog', intro='Neuigkeiten zu TwinPanes: neue Versionen, Funktionen und Hintergründe.',
               empty='Noch keine Beiträge.', other_lang='Englisch', in_lang='auf Englisch', translation='Diesen Beitrag gibt es auch auf Englisch',
               back='Alle Beiträge', feed='RSS-Feed', topics='Themen', period='Zeitraum', tagged='Thema: {}', home='de/', months=['Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli',
               'August', 'September', 'Oktober', 'November', 'Dezember'], index='de/blog/', flag_title='English'),
    'en': dict(blog='Blog', title='Blog', intro='News about TwinPanes: new versions, features and background.',
               empty='No posts yet.', other_lang='German', in_lang='in German', translation='This post is also available in German',
               back='All posts', feed='RSS feed', topics='Topics', period='Archive', tagged='Topic: {}', home='', months=['January', 'February', 'March', 'April', 'May', 'June', 'July',
               'August', 'September', 'October', 'November', 'December'], index='blog/', flag_title='Deutsch'),
}

FLAG_EN = ('<svg viewBox="0 0 60 30" style="display:block;height:18px;width:auto;border-radius:3px;box-shadow:0 0 0 1px rgba(0,0,0,.15)" aria-hidden="true">'
           '<clipPath id="uks2"><path d="M0 0v30h60V0z"/></clipPath><clipPath id="ukt2"><path d="M30 15h30v15zv15H0zH0V0zV0h30z"/></clipPath>'
           '<g clip-path="url(#uks2)"><path d="M0 0v30h60V0z" fill="#012169"/><path d="M0 0l60 30m0-30L0 30" stroke="#fff" stroke-width="6"/>'
           '<path d="M0 0l60 30m0-30L0 30" clip-path="url(#ukt2)" stroke="#C8102E" stroke-width="4"/><path d="M30 0v30M0 15h60" stroke="#fff" stroke-width="10"/>'
           '<path d="M30 0v30M0 15h60" stroke="#C8102E" stroke-width="6"/></g></svg>')
FLAG_DE = ('<svg viewBox="0 0 5 3" style="display:block;height:18px;width:auto;border-radius:3px;box-shadow:0 0 0 1px rgba(0,0,0,.15)" aria-hidden="true">'
           '<rect width="5" height="1"/><rect y="1" width="5" height="1" fill="#DD0000"/><rect y="2" width="5" height="1" fill="#FFCE00"/></svg>')

CSS = """:root{color-scheme:light dark;--bg:light-dark(#f6f1e6,#0b1f24);--ink:light-dark(#10282e,#efe9dc);--mute:light-dark(#4b6066,#a7bab7);--amb:#f2a922;--line:light-dark(#ddd6c6,#23393e)}
*{box-sizing:border-box}
body{background:var(--bg);color:var(--ink);font:17px/1.6 Inter,system-ui,sans-serif;margin:0}
main{max-width:720px;margin:0 auto;padding:40px 20px 80px}
a{color:inherit;text-decoration-color:var(--amb);text-underline-offset:3px}
.top{display:flex;align-items:center;justify-content:space-between;gap:16px;margin-bottom:32px}.other{font-weight:600;font-size:15px;display:inline-flex;align-items:center}
.home{display:inline-flex;align-items:center;gap:10px;text-decoration:none;font-weight:600}
.home img{width:36px;height:36px}.home span{color:var(--mute);font-weight:500}
h1{font-weight:700;letter-spacing:-.03em;font-size:clamp(30px,6vw,44px);line-height:1.1;margin:0 0 16px}
h2{font-size:22px;margin:36px 0 8px;letter-spacing:-.01em}h3{font-size:18px;margin:28px 0 6px}
ul,ol{padding-left:22px}li{margin:6px 0}
img{max-width:100%;height:auto;border-radius:10px;border:1px solid var(--line)}
blockquote{margin:20px 0;padding-left:16px;border-left:3px solid var(--amb);color:var(--mute)}
code{font:.9em 'JetBrains Mono',ui-monospace,Menlo,monospace;background:light-dark(#ece5d6,#14313a);padding:1px 5px;border-radius:5px}
pre{padding:14px 16px;background:light-dark(#fffdf8,#0f282e);border:1px solid var(--line);border-radius:10px;overflow-x:auto}pre code{background:none;padding:0}
hr{border:0;border-top:1px solid var(--line);margin:32px 0}
.meta{color:var(--mute);font-size:15px;margin:0 0 28px}
.lead{font-size:19px;color:var(--mute);margin:0 0 32px}
.posts{list-style:none;padding:0;margin:0}.posts li{margin:0;padding:22px 0;border-top:1px solid var(--line)}
.posts h3{margin:4px 0 6px;font-size:21px}.posts h3 a{text-decoration:none}.posts h3 a:hover{text-decoration:underline}
.posts p{margin:0;color:var(--mute)}.posts .chips{margin-top:8px}
.month{font-size:14px;font-weight:600;text-transform:uppercase;letter-spacing:.06em;color:var(--mute);margin:36px 0 0}
.crumb{margin:0 0 20px;font-size:15px}
.chips{display:flex;flex-wrap:wrap;gap:6px;align-items:center}
.chip{display:inline-block;font-size:13px;line-height:1.6;border:1px solid var(--line);border-radius:999px;padding:0 10px;text-decoration:none;color:var(--mute)}
a.chip:hover{border-color:var(--amb);color:var(--ink)}.chip.on{border-color:var(--amb);color:var(--ink);font-weight:600}.chip small{opacity:.7;margin-left:4px}
.filters{margin:0 0 8px;font-size:15px}.filters .chips{margin:0 0 10px}.filters b{color:var(--mute);font-weight:600;margin-right:4px;font-size:14px}
article .chips{margin:-18px 0 28px}
.tag{display:inline-block;font-size:12px;font-weight:600;letter-spacing:.04em;text-transform:uppercase;color:var(--mute);border:1px solid var(--line);border-radius:999px;padding:1px 8px;margin-left:8px;vertical-align:2px}
.note{color:var(--mute);font-size:15px;border-top:1px solid var(--line);padding-top:16px;margin-top:48px}"""


# ---------- Markdown ----------

def inline(text):
    """Inline-Markdown in HTML; Text wird zuerst maskiert."""
    codes = []
    def keep_code(m):
        codes.append('<code>' + html.escape(m.group(1)) + '</code>')
        return f'\x00{len(codes) - 1}\x00'
    text = re.sub(r'`([^`]+)`', keep_code, text)
    text = html.escape(text, quote=False)
    def img(m):
        return f'<img src="{html.escape(m.group(2))}" alt="{html.escape(m.group(1))}" loading="lazy">'
    text = re.sub(r'!\[([^\]]*)\]\(([^)\s]+)\)', img, text)
    def link(m):
        url = m.group(2)
        ext = url.startswith('http') and not url.startswith(SITE)
        return f'<a href="{html.escape(url)}"' + (' rel="noopener"' if ext else '') + f'>{m.group(1)}</a>'
    text = re.sub(r'\[([^\]]+)\]\(([^)\s]+)\)', link, text)
    text = re.sub(r'\*\*(.+?)\*\*', r'<strong>\1</strong>', text)
    text = re.sub(r'(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])', r'<em>\1</em>', text)
    text = re.sub(r'\x00(\d+)\x00', lambda m: codes[int(m.group(1))], text)
    return text


def markdown(src):
    out, para, lst, quote = [], [], None, []
    lines = src.replace('\r\n', '\n').split('\n')

    def flush():
        nonlocal lst
        if para:
            out.append('<p>' + inline(' '.join(para)) + '</p>'); para.clear()
        if lst:
            tag, items = lst
            out.append(f'<{tag}>' + ''.join(f'<li>{inline(i)}</li>' for i in items) + f'</{tag}>'); lst = None
        if quote:
            out.append('<blockquote>' + markdown('\n'.join(quote)) + '</blockquote>'); quote.clear()

    i = 0
    while i < len(lines):
        line = lines[i]
        if line.startswith('```'):
            flush()
            code = []
            i += 1
            while i < len(lines) and not lines[i].startswith('```'):
                code.append(lines[i]); i += 1
            out.append('<pre><code>' + html.escape('\n'.join(code)) + '</code></pre>')
        elif m := re.match(r'(#{1,3})\s+(.*)', line):
            flush()
            level = len(m.group(1)) + 1  # # im Beitrag = h2, die Seite hat schon h1
            out.append(f'<h{level}>{inline(m.group(2))}</h{level}>')
        elif re.fullmatch(r'\s*(-{3,}|\*{3,})\s*', line):
            flush(); out.append('<hr>')
        elif line.startswith('>'):
            if para or lst: flush()
            quote.append(line[1:].lstrip())
        elif m := re.match(r'\s*([-*]|\d+\.)\s+(.*)', line):
            if para or quote: flush()
            tag = 'ol' if m.group(1)[0].isdigit() else 'ul'
            if lst and lst[0] != tag: flush()
            if not lst: lst = (tag, [])
            lst[1].append(m.group(2))
        elif not line.strip():
            flush()
        elif lst and line.startswith('  '):
            lst[1][-1] += ' ' + line.strip()
        else:
            if lst or quote: flush()
            para.append(line.strip())
        i += 1
    flush()
    return '\n'.join(out)


# ---------- Beiträge ----------

def slugify(s):
    s = s.lower()
    for a, b in (('ä', 'ae'), ('ö', 'oe'), ('ü', 'ue'), ('ß', 'ss')):
        s = s.replace(a, b)
    s = unicodedata.normalize('NFKD', s).encode('ascii', 'ignore').decode()
    return re.sub(r'[^a-z0-9]+', '-', s).strip('-')


def split_tags(value):
    """'Thema, anderes Thema' -> Liste; doppelte (gleicher slug) fallen weg."""
    out, seen = [], set()
    for x in (value or '').split(','):
        x = ' '.join(x.split())
        if x and slugify(x) and slugify(x) not in seen:
            seen.add(slugify(x))
            out.append(x)
    return out

def read_post(path):
    text = path.read_text(encoding='utf8')
    m = re.match(r'---\n(.*?)\n---\n(.*)', text, re.S)
    if not m:
        sys.exit(f'{path.name}: Kopf zwischen zwei Zeilen "---" fehlt')
    meta = {}
    for line in m.group(1).splitlines():
        if ':' in line:
            k, v = line.split(':', 1)
            meta[k.strip().lower()] = v.strip()
    for key in ('title', 'date', 'lang'):
        if not meta.get(key):
            sys.exit(f'{path.name}: Angabe "{key}" fehlt')
    if meta['lang'] not in UI:
        sys.exit(f'{path.name}: lang muss de oder en sein')
    try:
        meta['date_obj'] = dt.date.fromisoformat(meta['date'])
    except ValueError:
        sys.exit(f'{path.name}: date muss JJJJ-MM-TT sein')
    slug = meta.get('slug') or re.sub(r'^\d{4}-\d{2}-\d{2}-', '', path.stem)
    if not re.fullmatch(r'[a-z0-9]+(-[a-z0-9]+)*', slug):
        sys.exit(f'{path.name}: slug "{slug}" nur aus a–z, 0–9 und Bindestrichen')
    meta['slug'] = slug
    meta['body'] = m.group(2).strip()
    meta['draft'] = meta.get('draft', '').lower() in ('true', 'ja', 'yes', '1')
    meta['tags'] = split_tags(meta.get('tags'))
    meta['file'] = path.name
    return meta


def check_style(p):
    """Hinweise nach Rainers Textregeln, brechen nicht ab."""
    warn = []
    text = p['title'] + '\n' + p.get('summary', '') + '\n' + p['body']
    prose = re.sub(r'```.*?```|`[^`]*`|\]\([^)]*\)', '', text, flags=re.S)
    if '—' in prose or ' – ' in prose:
        warn.append('Gedankenstrich (— oder –)')
    if p['lang'] == 'de' and re.search(r'"[^"\n]+"', prose):
        warn.append('gerade Anführungszeichen statt „…“')
    for w in warn:
        print(f'  Hinweis {p["file"]}: {w}')


def fmt_date(d, lang):
    m = UI[lang]['months'][d.month - 1]
    return f'{d.day}. {m} {d.year}' if lang == 'de' else f'{d.day} {m} {d.year}'


def chip(text, href=None, count=None, on=False):
    small = f'<small>{count}</small>' if count is not None else ''
    cls = 'chip on' if on else 'chip'
    if href and not on:
        return f'<a class="{cls}" href="{href}">{html.escape(text)}{small}</a>'
    return f'<span class="{cls}">{html.escape(text)}{small}</span>'


def article_html(p, tr=None):
    """Inhalt einer Beitragsseite (liegt in blog/, eine Ebene tief); auch für die Vorschau im Editor."""
    lang, t = p['lang'], UI[p['lang']]
    index_href = '../' + t['index']
    tags = ''.join(chip(x, f'{index_href}tag/{slugify(x)}.html') for x in p.get('tags', []))
    note = f'<p class="note"><a href="{tr["slug"]}.html" hreflang="{tr["lang"]}">{t["translation"]}</a> · ' if tr else '<p class="note">'
    note += f'<a href="{index_href}">{t["back"]}</a> · <a href="feed.xml">{t["feed"]}</a></p>'
    try:
        date = f'<time datetime="{p["date"]}">{fmt_date(dt.date.fromisoformat(p["date"]), lang)}</time>'
    except ValueError:
        date = html.escape(p.get('date', ''))
    return (f'<p class="crumb"><a href="{index_href}">← {t["back"]}</a></p>\n'
            f'<article>\n<h1>{inline(p["title"])}</h1>\n<p class="meta">{date}</p>\n'
            + (f'<p class="chips">{tags}</p>\n' if tags else '')
            + f'{markdown(p["body"])}\n</article>\n{note}')


def filters_html(shown, lang, up, active=None):
    """Themen und Monate der gezeigten Beiträge als Links; up führt zur Website-Wurzel."""
    t = UI[lang]
    base = up + t['index']
    tags, months = {}, {}
    for p in shown:
        for x in p['tags']:
            tags.setdefault(slugify(x), [x, 0])[1] += 1
        key = p['date'][:7]
        months[key] = months.get(key, 0) + 1
    out = []
    if tags:
        items = [chip(t['back'], base, on=active is None)]  # auf der Übersicht hervorgehoben, auf Themenseiten Link
        items += [chip(name, f'{base}tag/{s}.html', n, on=s == active) for s, (name, n) in sorted(tags.items(), key=lambda kv: kv[1][0].casefold())]
        out.append(f'<p class="chips"><b>{t["topics"]}</b>{"".join(items)}</p>')
    if months and not active:
        items = [chip(f'{t["months"][int(k[5:]) - 1]} {k[:4]}', f'#{k}', n) for k, n in months.items()]
        out.append(f'<p class="chips"><b>{t["period"]}</b>{"".join(items)}</p>')
    return f'<nav class="filters">{"".join(out)}</nav>' if out else ''


def listing_html(shown, lang, up):
    """Beitragsliste nach Monaten gegliedert."""
    t = UI[lang]
    out, month = [], None
    for p in shown:
        key = p['date'][:7]
        if key != month:
            if month:
                out.append('</ul>')
            month = key
            out.append(f'<h2 class="month" id="{key}">{t["months"][p["date_obj"].month - 1]} {p["date_obj"].year}</h2><ul class="posts">')
        tag = '' if p['lang'] == lang else f'<span class="tag" lang="{lang}">{t["in_lang"]}</span>'
        summary = f'<p lang="{p["lang"]}">{inline(p["summary"])}</p>' if p.get('summary') else ''
        chips = ''.join(chip(x, f'{up}{t["index"]}tag/{slugify(x)}.html') for x in p['tags'])
        out.append(f'<li><time class="meta" datetime="{p["date"]}">{fmt_date(p["date_obj"], lang)}</time>'
                   f'<h3 lang="{p["lang"]}"><a href="{up}blog/{p["slug"]}.html">{inline(p["title"])}</a>{tag}</h3>{summary}'
                   + (f'<p class="chips" lang="{p["lang"]}">{chips}</p>' if chips else '') + '</li>')
    if month:
        out.append('</ul>')
    return ''.join(out) or f'<p>{t["empty"]}</p>'


def head_extra(lang, title, description, url, alternates=(), ld=None):
    """Vorschaukarte (Open Graph/Twitter), Sprachverweise und Datenfelder (JSON-LD) für den Seitenkopf.
    alternates: [(sprache, absolute Adresse)], die Seite selbst eingeschlossen."""
    e = lambda x: html.escape(x or '', quote=True)
    out = [f'<link rel="alternate" hreflang="{l}" href="{e(u)}">' for l, u in alternates]
    out += ['<meta property="og:type" content="{}">'.format('article' if ld and ld.get('@type') == 'BlogPosting' else 'website'),
            '<meta property="og:site_name" content="TwinPanes">',
            f'<meta property="og:title" content="{e(title)}">',
            f'<meta property="og:url" content="{e(url)}">',
            f'<meta property="og:locale" content="{"de_DE" if lang == "de" else "en_US"}">',
            f'<meta property="og:image" content="{SITE}/brand/og-image.png">',
            '<meta property="og:image:width" content="1200">', '<meta property="og:image:height" content="630">',
            '<meta name="twitter:card" content="summary_large_image">']
    if description:
        out.insert(len(alternates) + 3, f'<meta property="og:description" content="{e(description)}">')
    if ld:
        ld = {'@context': 'https://schema.org', **ld}
        out.append('<script type="application/ld+json">' + json.dumps(ld, ensure_ascii=False).replace('</', '<\\/') + '</script>')
    return '\n'.join(out) + '\n'


AUTHOR = {'@type': 'Person', '@id': 'https://clodius.de/#rainer', 'name': 'Rainer Clodius', 'url': 'https://clodius.de/', 'sameAs': ['https://mastodon.social/@rainerc']}


def page(lang, title, body, depth, other_href, canonical, description='', extra=''):
    """depth: Ordnertiefe der Seite unter der Website-Wurzel (für relative Pfade).
    extra: weitere Zeilen für den Seitenkopf (head_extra)."""
    up = '../' * depth
    t = UI[lang]
    other_lang = 'en' if lang == 'de' else 'de'
    flag = FLAG_EN if lang == 'de' else FLAG_DE
    desc = f'<meta name="description" content="{html.escape(description)}">\n' if description else ''
    return f"""<!doctype html>
<html lang="{lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)} · TwinPanes</title>
{desc}<link rel="canonical" href="{SITE}/{canonical}">
{extra}
<link rel="alternate" type="application/rss+xml" title="TwinPanes Blog" href="{up}blog/feed.xml">
<link href="{up}fonts/fonts.css" rel="stylesheet">
<link rel="icon" type="image/png" href="{up}icon.png?v=d">
<style>
{CSS}
</style>
</head>
<body>
<main>
<nav class="top"><a class="home" href="{up}{t['home']}"><img src="{up}icon.png?v=d" alt="">TwinPanes <span>{t['blog']}</span></a><a title="{UI[lang]['flag_title']}" aria-label="{UI[lang]['flag_title']}" class="other" href="{other_href}" hreflang="{other_lang}" lang="{other_lang}">{flag}</a></nav>
{body}
</main>
</body>
</html>
"""


def build(target, with_drafts=False):
    target = Path(target).expanduser().resolve()
    if not (target / 'icon.png').exists():
        sys.exit(f'{target} sieht nicht wie der Website-Ordner aus (icon.png fehlt)')
    posts = [read_post(p) for p in sorted(POSTS.glob('*.md'))]
    posts = [p for p in posts if with_drafts or not p['draft']]
    slugs = {}
    for p in posts:
        if p['slug'] in slugs:
            sys.exit(f'slug "{p["slug"]}" doppelt: {slugs[p["slug"]]} und {p["file"]}')
        slugs[p['slug']] = p['file']
        check_style(p)
    by_slug = {p['slug']: p for p in posts}
    for p in posts:
        tr = p.get('translation')
        if tr and tr not in by_slug:
            print(f'  Hinweis {p["file"]}: Übersetzung "{tr}" nicht gefunden, Verknüpfung entfällt')
            p['translation'] = ''
    posts.sort(key=lambda p: (p['date_obj'], p['slug']), reverse=True)

    blog, de_blog = target / 'blog', target / 'de' / 'blog'
    for d in (blog, de_blog):
        if d.exists():
            shutil.rmtree(d)
    blog.mkdir(parents=True)
    de_blog.mkdir(parents=True)
    if IMAGES.exists():
        shutil.copytree(IMAGES, blog / 'img')

    # Beiträge: blog/<slug>.html, eine Ebene tief
    for p in posts:
        lang, t = p['lang'], UI[p['lang']]
        tr = by_slug.get(p.get('translation') or '')
        other_href = f'{tr["slug"]}.html' if tr else '../' + UI['en' if lang == 'de' else 'de']['index']
        body = article_html(p, tr)
        url = f'{SITE}/blog/{p["slug"]}'
        alternates = [(lang, url)] + ([(tr['lang'], f'{SITE}/blog/{tr["slug"]}')] if tr else [])
        ld = {'@type': 'BlogPosting', 'headline': p['title'], 'description': p.get('summary', ''),
              'datePublished': p['date'], 'inLanguage': lang, 'url': url, 'mainEntityOfPage': url,
              'image': f'{SITE}/brand/og-image.png', 'keywords': p.get('tags', []),
              'author': AUTHOR, 'publisher': AUTHOR,
              'isPartOf': {'@type': 'Blog', 'name': 'TwinPanes Blog', 'url': f'{SITE}/{"de/" if lang == "de" else ""}blog/'},
              'about': {'@type': 'SoftwareApplication', 'name': 'TwinPanes', 'url': f'{SITE}/', 'operatingSystem': 'macOS'}}
        if tr:
            ld['workTranslation' if lang == 'de' else 'translationOfWork'] = {'@type': 'BlogPosting', 'url': f'{SITE}/blog/{tr["slug"]}', 'inLanguage': tr['lang']}
        extra = head_extra(lang, p['title'], p.get('summary', ''), url, alternates, ld)
        (blog / f'{p["slug"]}.html').write_text(
            page(lang, p['title'], body, 1, other_href, f'blog/{p["slug"]}', p.get('summary', ''), extra), encoding='utf8')

    # Übersichten: alle Beiträge; hat ein Beitrag eine Fassung in der Sprache der Übersicht, nur diese
    for lang, folder, depth, canonical in (('en', blog, 1, 'blog/'), ('de', de_blog, 2, 'de/blog/')):
        t = UI[lang]
        shown = [p for p in posts if p['lang'] == lang or not (p.get('translation') and by_slug[p['translation']]['lang'] == lang)]
        up = '../' * depth
        other_href = up + UI['de' if lang == 'en' else 'en']['index']
        body = (f'<h1>{t["title"]}</h1>\n<p class="lead">{t["intro"]}</p>\n{filters_html(shown, lang, up)}\n'
                f'{listing_html(shown, lang, up)}\n<p class="note"><a href="{up}blog/feed.xml">{t["feed"]}</a></p>')
        alternates = [('en', f'{SITE}/blog/'), ('de', f'{SITE}/de/blog/')]
        ld = {'@type': 'Blog', 'name': 'TwinPanes Blog', 'url': f'{SITE}/{canonical}', 'inLanguage': lang,
              'description': t['intro'], 'author': AUTHOR, 'publisher': AUTHOR}
        extra = head_extra(lang, f'{t["title"]} · TwinPanes', t['intro'], f'{SITE}/{canonical}', alternates, ld)
        (folder / 'index.html').write_text(page(lang, t['title'], body, depth, other_href, canonical, t['intro'], extra), encoding='utf8')

        # Themenseiten: <Übersicht>/tag/<thema>.html, eine Ebene tiefer
        names = {}
        for p in shown:
            for x in p['tags']:
                names.setdefault(slugify(x), x)
        if names:
            (folder / 'tag').mkdir()
        tup = up + '../'
        for s, name in names.items():
            tagged = [p for p in shown if s in {slugify(x) for x in p['tags']}]
            title = t['tagged'].format(name)
            body = (f'<p class="crumb"><a href="../">← {t["back"]}</a></p>\n<h1>{html.escape(title)}</h1>\n'
                    f'{filters_html(shown, lang, tup, active=s)}\n{listing_html(tagged, lang, tup)}')
            (folder / 'tag' / f'{s}.html').write_text(
                page(lang, title, body, depth + 1, tup + UI['de' if lang == 'en' else 'en']['index'], f'{canonical}tag/{s}'), encoding='utf8')

    # RSS 2.0 mit allen Beiträgen
    def rfc822(d):
        return dt.datetime(d.year, d.month, d.day, 9, 0, tzinfo=dt.timezone.utc).strftime('%a, %d %b %Y %H:%M:%S +0000')
    items = ''.join(
        f'<item><title>{html.escape(p["title"])}</title><link>{SITE}/blog/{p["slug"]}</link>'
        f'<guid isPermaLink="true">{SITE}/blog/{p["slug"]}</guid><pubDate>{rfc822(p["date_obj"])}</pubDate>'
        f'<description>{html.escape(p.get("summary", ""))}</description>'
        + ''.join(f'<category>{html.escape(x)}</category>' for x in p['tags']) + '</item>' for p in posts[:30])
    newest = rfc822(posts[0]['date_obj']) if posts else rfc822(dt.date.today())
    feed = (f'<?xml version="1.0" encoding="utf-8"?>\n<rss version="2.0"><channel><title>TwinPanes Blog</title>'
            f'<link>{SITE}/blog/</link><description>{UI["en"]["intro"]} / {UI["de"]["intro"]}</description>'
            f'<lastBuildDate>{newest}</lastBuildDate>{items}</channel></rss>\n')
    (blog / 'feed.xml').write_text(feed, encoding='utf8')

    drafts = sum(p['draft'] for p in posts)
    print(f'{len(posts)} Beiträge nach {target}' + (f' (davon {drafts} Entwürfe)' if drafts else ''))


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    if len(args) != 1:
        sys.exit(__doc__)
    build(args[0], with_drafts='--entwuerfe' in sys.argv)
