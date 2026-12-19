#!/usr/bin/env python3
"""Blog-Editor für twinpanes.com und clodius.de: lokale Web-Oberfläche, nur Standardbibliothek.

Aufruf:
    python3 -I scripts/blog-editor.py [--port 8790] [--ohne-browser]
    scripts/blog-editor-starten.sh  (im Hintergrund, für den Kurzbefehl)

Startet einen Server auf 127.0.0.1 und öffnet den Editor im Standardbrowser.
Strg-C im Terminal beendet ihn samt einer von ihm gestarteten Vorschau.
Bedienung: blog/README.md

twinpanes.com: Der Editor schreibt nur in blog/posts/ und blog/img/; „Seiten erzeugen“
ruft scripts/blog.py auf (schreibt website/public/blog/ und website/public/de/blog/).
Committen nimmt nur diese Ordner mit; Hochladen läuft über scripts/website.sh.
clodius.de (nur wenn ~/clodius-website/blog.py da ist): Beiträge in ~/clodius-website/blog,
Erzeugen, Vorschau und Hochladen über ~/clodius-website/blog.py, kein Git.
"""
import contextlib
import datetime as dt
import importlib.util
import io
import json
import mimetypes
import os
import re
import secrets
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import traceback
import unicodedata
import urllib.request
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import unquote, urlsplit

REPO = Path(__file__).resolve().parent.parent
SCRIPTS = REPO / 'scripts'
CLODIUS = Path.home() / 'clodius-website' / 'blog.py'


def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


blog = load_module('blog', SCRIPTS / 'blog.py')
clodius = load_module('clodius_blog', CLODIUS) if CLODIUS.is_file() else None


class Site:
    def __init__(self, key, name, posts, images, public, port, langs):
        self.key, self.name, self.posts, self.images = key, name, posts, images
        self.public, self.port, self.langs = public, port, langs


SITES = {'twinpanes': Site('twinpanes', 'twinpanes.com', blog.POSTS, blog.IMAGES, REPO / 'website' / 'public', 8788, ('de', 'en'))}
if clodius:
    SITES['clodius'] = Site('clodius', 'clodius.de', clodius.POSTS, clodius.IMAGES, clodius.PUBLIC, clodius.PORT, ('de',))
CURRENT = threading.local()  # Website der laufenden Anfrage (jede Anfrage hat ihren eigenen Thread)


def site():
    return CURRENT.site


GIT_PATHS = ['blog', 'website/public/blog', 'website/public/de/blog']
TOKEN = secrets.token_urlsafe(24)
LOCK = threading.Lock()
PORT = 8790
SLUG_RE = re.compile(r'[a-z0-9]+(-[a-z0-9]+)*')
KNOWN = ('title', 'date', 'lang', 'summary', 'slug', 'translation', 'tags', 'draft')
CONVERT = ('.png', '.jpg', '.jpeg', '.tif', '.tiff', '.heic', '.heif')
KEEP = ('.webp', '.gif', '.svg', '.avif')
MAX_WIDTH = 1440  # Textspalte 720 px, doppelt für Retina
preview_proc = None
# Stand des Codes beim Start; blog-editor-starten.sh vergleicht ihn und startet einen veralteten Editor neu
CODE_STAMP = '-'.join(str(int(f.stat().st_mtime)) for f in (Path(__file__).resolve(), SCRIPTS / 'blog.py') + ((CLODIUS,) if clodius else ()))

mimetypes.add_type('image/webp', '.webp')
mimetypes.add_type('image/avif', '.avif')


class Fehler(Exception):
    pass


# ---------- Beiträge lesen und schreiben ----------

def one_line(s):
    return ' '.join(str(s or '').split())


def slugify(s):
    s = s.lower()
    for a, b in (('ä', 'ae'), ('ö', 'oe'), ('ü', 'ue'), ('ß', 'ss')):
        s = s.replace(a, b)
    s = unicodedata.normalize('NFKD', s).encode('ascii', 'ignore').decode()
    return re.sub(r'[^a-z0-9]+', '-', s).strip('-')


def derived_slug(filename):
    return re.sub(r'^\d{4}-\d{2}-\d{2}-', '', Path(filename).stem)


def parse(path):
    text = path.read_text(encoding='utf8').replace('\r\n', '\n')
    m = re.match(r'---\n(.*?)\n---\n?(.*)', text, re.S)
    if not m:
        raise Fehler(f'{path.name}: Kopf zwischen zwei Zeilen "---" fehlt')
    meta, extra = {}, []
    for line in m.group(1).splitlines():
        if ':' in line:
            k, v = line.split(':', 1)
            if k.strip().lower() in KNOWN:
                meta[k.strip().lower()] = v.strip()
                continue
        extra.append(line)
    return dict(file=path.name, title=meta.get('title', ''), date=meta.get('date', ''),
                lang=meta.get('lang', ''), summary=meta.get('summary', ''),
                slug=meta.get('slug') or derived_slug(path.name),
                translation=meta.get('translation', ''), tags=', '.join(blog.split_tags(meta.get('tags'))),
                draft=meta.get('draft', '').lower() in ('true', 'ja', 'yes', '1'),
                body=m.group(2).strip('\n'), extra=extra)


def serialize(p):
    lines = ['---', f'title: {one_line(p["title"])}', f'date: {p["date"]}', f'lang: {p["lang"]}']
    if p.get('slug') and p['slug'] != derived_slug(p['file']):
        lines.append(f'slug: {p["slug"]}')
    if one_line(p.get('summary')):
        lines.append(f'summary: {one_line(p["summary"])}')
    if p.get('translation'):
        lines.append(f'translation: {p["translation"]}')
    if blog.split_tags(p.get('tags')):
        lines.append('tags: ' + ', '.join(blog.split_tags(p['tags'])))
    if p.get('draft'):
        lines.append('draft: true')
    lines += p.get('extra') or []
    lines.append('---')
    return '\n'.join(lines) + '\n' + p['body'].strip('\n') + '\n'


def write(p):
    target = site().posts / p['file']
    tmp = target.with_name('.' + target.name + '.tmp')
    tmp.write_text(serialize(p), encoding='utf8')
    os.replace(tmp, target)


def all_posts():
    """Alle Beiträge; unlesbare kommen mit 'error' zurück."""
    out = []
    for path in sorted(site().posts.glob('*.md')):
        try:
            out.append(parse(path))
        except (Fehler, UnicodeDecodeError) as e:
            out.append(dict(file=path.name, error=str(e), title=path.name, date='', lang='', slug='', draft=False))
    out.sort(key=lambda p: (p.get('date') or '', p['file']), reverse=True)
    return out


def summary_of(p):
    return {k: p.get(k) for k in ('file', 'title', 'date', 'lang', 'slug', 'translation', 'tags', 'draft', 'summary', 'error')}


# ---------- Aktionen ----------

def api_posts(_):
    images = sorted(f.name for f in site().images.glob('*') if f.is_file() and not f.name.startswith('.')) if site().images.exists() else []
    return dict(posts=[summary_of(p) for p in all_posts()], images=images, git=git_status(),
                cwebp=bool(find_cwebp()), offen=clodius.offene_twinpanes() if clodius else [])


def api_post(d):
    path = site().posts / Path(d.get('file', '')).name
    if not path.is_file():
        raise Fehler('Beitrag nicht gefunden')
    p = parse(path)
    p.pop('extra')
    return p


def api_save(d):
    old = Path(d['file']).name if d.get('file') else None
    title = one_line(d.get('title'))
    if not title:
        raise Fehler('Der Titel fehlt.')
    date = (d.get('date') or '').strip()
    try:
        dt.date.fromisoformat(date)
    except ValueError:
        raise Fehler('Das Datum muss JJJJ-MM-TT sein.')
    lang = d.get('lang')
    if lang not in site().langs:
        raise Fehler(f'Sprache muss {" oder ".join(site().langs)} sein.')
    slug = (d.get('slug') or '').strip() or slugify(title)
    if not SLUG_RE.fullmatch(slug):
        raise Fehler(f'Adresse "{slug}": nur a–z, 0–9 und einzelne Bindestriche.')

    if slug == 'index':
        raise Fehler('Die Adresse "index" ist für die Übersicht reserviert.')
    posts = [p for p in all_posts() if not p.get('error')]
    oldp = next((p for p in posts if p['file'] == old), None)
    if old and not oldp:
        raise Fehler(f'{old} gibt es nicht mehr (oder er ist unlesbar).')
    others = [p for p in posts if p['file'] != old]
    clash = next((p for p in others if p['slug'] == slug), None)
    if clash:
        hint = ' Titel übersetzen oder die Adresse ändern.' if not (d.get('slug') or '').strip() or clash['lang'] != lang else ''
        raise Fehler(f'Die Adresse "{slug}" hat schon {clash["file"]}.{hint}')
    newfile = f'{date}-{slug}.md'
    if newfile != old and (site().posts / newfile).exists():
        raise Fehler(f'{newfile} gibt es schon.')
    tr = (d.get('translation') or '').strip()
    if tr:
        partner = next((p for p in others if p['slug'] == tr), None)
        if not partner:
            raise Fehler(f'Übersetzung "{tr}" nicht gefunden.')
        if partner['lang'] == lang:
            raise Fehler('Die Übersetzung muss in der anderen Sprache sein.')

    p = dict(file=newfile, title=title, date=date, lang=lang, summary=d.get('summary', ''), slug=slug,
             translation=tr, tags=d.get('tags', ''), draft=bool(d.get('draft')), body=d.get('body', ''),
             extra=oldp['extra'] if oldp else [])
    site().posts.mkdir(parents=True, exist_ok=True)
    write(p)
    if old and old != newfile:
        (site().posts / old).unlink()

    # Verknüpfungen in beide Richtungen stimmig halten
    old_slug = oldp['slug'] if oldp else None
    changed = []
    for q in others:
        want = q['translation']
        if tr and q['slug'] == tr:
            want = slug
        elif q['translation'] and q['translation'] in (old_slug, slug):
            want = ''  # zeigte auf diesen Beitrag, ist aber nicht mehr seine Übersetzung
        elif tr and q['translation'] == tr:
            want = ''  # zeigte auf die neue Übersetzung dieses Beitrags
        if want != q['translation']:
            q['translation'] = want
            write(q)
            changed.append(q['file'])
    return dict(file=newfile, slug=slug, changed=changed)


def api_delete(d):
    path = site().posts / Path(d.get('file', '')).name
    if not path.is_file():
        raise Fehler('Beitrag nicht gefunden')
    p = parse(path)
    trash = Path.home() / '.Trash'
    target = trash / path.name
    n = 2
    while target.exists():
        target = trash / f'{path.stem} {n}{path.suffix}'
        n += 1
    shutil.move(str(path), str(target))
    changed = []
    for q in all_posts():
        if not q.get('error') and q['translation'] == p['slug']:
            q['translation'] = ''
            write(q)
            changed.append(q['file'])
    return dict(trash=str(target), changed=changed)


def api_bulk(d):
    """Mehrere Beiträge auf einmal: Themen hinzufügen/entfernen, Entwurf setzen/aufheben."""
    files = [Path(f).name for f in d.get('files') or []]
    if not files:
        raise Fehler('Keine Beiträge ausgewählt.')
    add = blog.split_tags(d.get('add_tags') or '')
    remove = {blog.slugify(x) for x in d.get('remove_tags') or []}
    draft = d.get('draft')
    changed = []
    for f in files:
        path = site().posts / f
        if not path.is_file():
            raise Fehler(f'{f} gibt es nicht mehr.')
        p = parse(path)
        old = blog.split_tags(p['tags'])
        new = [x for x in old if blog.slugify(x) not in remove]
        for x in add:
            if blog.slugify(x) not in {blog.slugify(y) for y in new}:
                new.append(x)
        new_draft = p['draft'] if draft is None else bool(draft)
        if new != old or new_draft != p['draft']:
            p['tags'], p['draft'] = ', '.join(new), new_draft
            write(p)
            changed.append(f)
    return dict(changed=changed)


def style_warnings(p):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        blog.check_style(dict(title=p.get('title', ''), summary=p.get('summary', ''), body=p.get('body', ''),
                              lang=p.get('lang', 'de'), file=''))
    return [re.sub(r'^\s*Hinweis [^:]*:\s*', '', line) for line in buf.getvalue().splitlines() if line.strip()]


def api_render(d):
    lang = d.get('lang') if d.get('lang') in blog.UI else 'de'
    title = one_line(d.get('title')) or '(ohne Titel)'
    slug = (d.get('slug') or '').strip() or slugify(title)
    if site().key == 'clodius':
        page = clodius.beitrag_seite(dict(title=title, date=d.get('date', ''), body=d.get('body', ''), slug=slug,
                                          summary=one_line(d.get('summary')), tags=blog.split_tags(d.get('tags'))))
    else:
        page = twinpanes_page(d, lang, title, slug)
    page = page.replace('<head>', f'<head>\n<base href="/site/{site().key}/blog/" target="_blank">', 1)
    warnings = style_warnings(d)
    if not one_line(d.get('summary')):
        warnings.append('Kurzfassung fehlt (erscheint in der Übersicht und im Feed)')
    for m in re.finditer(r'!\[[^\]]*\]\((img/[^)\s]+)\)', d.get('body', '')):
        if not (site().images / m.group(1)[4:]).is_file():
            warnings.append(f'Bild fehlt: {m.group(1)}')
    return dict(html=page, warnings=warnings)


def twinpanes_page(d, lang, title, slug):
    body = blog.article_html(dict(lang=lang, title=title, date=d.get('date', ''), body=d.get('body', ''),
                                  tags=blog.split_tags(d.get('tags'))))
    return blog.page(lang, title, body, 1, '#', f'blog/{slug}', one_line(d.get('summary')))


def run(args, timeout=120, stdin=None):
    r = subprocess.run(args, cwd=REPO, capture_output=True, text=True, timeout=timeout, input=stdin)
    out = re.sub(r'\x1b\[[0-9;]*[A-Za-z]', '', (r.stdout or '') + (r.stderr or ''))
    return r.returncode, out.strip()


def build(drafts):
    if site().key == 'clodius':  # public/ bleibt immer ohne Entwürfe, die gibt es nur in der Vorschau
        code, out = run([sys.executable, '-I', str(CLODIUS)])
        if code:
            raise Fehler('Seiten erzeugen fehlgeschlagen:\n' + out)
        return out
    code, out = run([sys.executable, '-I', str(SCRIPTS / 'blog.py'), str(site().public)] + (['--entwuerfe'] if drafts else []))
    if code:
        raise Fehler('Seiten erzeugen fehlgeschlagen:\n' + out)
    return out


def api_build(d):
    with LOCK:
        return dict(output=build(bool(d.get('drafts'))), git=git_status())


def stop_preview():
    global preview_proc
    if preview_proc and preview_proc.poll() is None:
        with contextlib.suppress(ProcessLookupError):
            os.killpg(preview_proc.pid, signal.SIGTERM)
        with contextlib.suppress(subprocess.TimeoutExpired):
            preview_proc.wait(5)
    preview_proc = None


def api_preview(d):
    global preview_proc
    path = re.sub(r'[^a-z0-9/._-]', '', d.get('path') or 'blog/')
    with LOCK:
        out = build(bool(d.get('drafts')))
        stop_preview()
        log = tempfile.NamedTemporaryFile('w+', prefix='blog-editor-vorschau.', suffix='.log', delete=False)
        cmd = ['/bin/zsh', str(SCRIPTS / 'website.sh'), '--vorschau', path]
        if site().key == 'clodius':
            cmd = [sys.executable, '-u', '-I', str(CLODIUS), '--vorschau', path] + (['--entwuerfe'] if d.get('drafts') else [])
        preview_proc = subprocess.Popen(cmd, cwd=REPO,
                                        stdout=log, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL,
                                        start_new_session=True)
        for _ in range(100):
            if preview_proc.poll() is not None:
                log.seek(0)
                raise Fehler('Vorschau ließ sich nicht starten:\n' + log.read())
            with contextlib.suppress(OSError):
                urllib.request.urlopen(f'http://127.0.0.1:{site().port}/', timeout=1).close()
                break
            time.sleep(0.1)
        else:
            raise Fehler('Vorschau antwortet nicht.')
        url = f'http://localhost:{site().port}/{path}'
    return dict(output=out + f'\nVorschau: {url} (öffnet im Standardbrowser, enthält Entwürfe: {"ja" if d.get("drafts") else "nein"})',
                url=url, git=git_status())


def git_status():
    if site().key != 'twinpanes':
        return []
    r = subprocess.run(['git', 'status', '--porcelain=v1', '--untracked-files=all', '--'] + GIT_PATHS,
                       cwd=REPO, capture_output=True, text=True)
    return [line for line in r.stdout.splitlines() if line.strip()] if r.returncode == 0 else []


def api_git(_):
    return dict(git=git_status())


def api_commit(d):
    if site().key != 'twinpanes':
        raise Fehler(f'{site().name} liegt nicht in Git.')
    msg = (d.get('message') or '').strip()
    if not msg:
        raise Fehler('Commit-Nachricht fehlt.')
    with LOCK:
        log = ['Seiten ohne Entwürfe erzeugt: ' + build(False)]
        code, out = run(['git', 'add', '-A', '--'] + GIT_PATHS)
        if code:
            raise Fehler(out)
        if subprocess.run(['git', 'diff', '--cached', '--quiet', '--'] + GIT_PATHS, cwd=REPO).returncode == 0:
            return dict(output='\n'.join(log + ['Nichts zu committen.']), git=git_status())
        code, out = run(['git', 'commit', '-m', msg, '--'] + GIT_PATHS)
        log.append(out)
        if code:
            raise Fehler('\n'.join(log))
        code, out = run(['git', 'push', 'origin', 'HEAD:main'], timeout=180)
        log.append(out)
        if code:
            # Meist ist main inzwischen weiter: einmal neu aufsetzen und erneut versuchen
            code, out = run(['git', 'pull', '--rebase', 'origin', 'main'], timeout=180)
            log.append(out)
            if code:
                raise Fehler('\n'.join(log + ['Commit liegt lokal, Push fehlgeschlagen. Bitte im Terminal klären.']))
            code, out = run(['git', 'push', 'origin', 'HEAD:main'], timeout=180)
            log.append(out)
            if code:
                raise Fehler('\n'.join(log + ['Commit liegt lokal, Push fehlgeschlagen.']))
        return dict(output='\n'.join(log), git=git_status())


def api_upload(d):
    if d.get('confirm') != 'hochladen':
        raise Fehler('Hochladen nicht bestätigt.')
    if d.get('site') != site().key:
        raise Fehler('Hochladen abgebrochen: Die bestätigte Website passt nicht zur gewählten.')
    if site().key == 'clodius':
        with LOCK:
            code, out = run([sys.executable, '-u', '-I', str(CLODIUS), '--hochladen'], timeout=900, stdin='ja\n')
            if code:
                raise Fehler(out + '\nHochladen fehlgeschlagen.')
            return dict(output=out)
    with LOCK:
        log = ['Seiten ohne Entwürfe erzeugt: ' + build(False)]
        code, out = run(['/bin/zsh', str(SCRIPTS / 'website.sh'), '--hochladen'], timeout=900, stdin='ja\n')
        log.append(out)
        if code:
            raise Fehler('\n'.join(log + ['Hochladen fehlgeschlagen.']))
        return dict(output='\n'.join(log), git=git_status())


def find_cwebp():
    return shutil.which('cwebp') or next((p for p in ('/opt/homebrew/bin/cwebp', '/usr/local/bin/cwebp') if os.path.exists(p)), None)


def sips_value(path, key):
    code, out = run(['/usr/bin/sips', '-g', key, str(path)])
    m = re.search(rf'{key}:\s*(\S+)', out)
    return m.group(1) if code == 0 and m else ''


def unique_image(base, ext):
    site().images.mkdir(parents=True, exist_ok=True)
    target, n = site().images / f'{base}{ext}', 2
    while target.exists():
        target = site().images / f'{base}-{n}{ext}'
        n += 1
    return target


def add_image(name, data):
    stem, ext = os.path.splitext(Path(name).name)
    ext = ext.lower()
    base = slugify(stem) or 'bild'
    cwebp = find_cwebp()
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / ('quelle' + ext)
        src.write_bytes(data)
        if ext in CONVERT and cwebp:
            # cwebp beachtet weder HEIC noch die EXIF-Drehung: vorher per sips nach PNG, gedreht
            turn = {'3': '180', '6': '90', '8': '270'}.get(sips_value(src, 'orientation'), '')
            if ext in ('.heic', '.heif') or turn:
                png = Path(tmp) / 'gedreht.png'
                code, out = run(['/usr/bin/sips', '-s', 'format', 'png'] + (['-r', turn] if turn else []) + [str(src), '--out', str(png)])
                if code:
                    raise Fehler('sips: ' + out)
                src = png
            target = unique_image(base, '.webp')
            args = [cwebp, '-quiet', '-q', '85', '-metadata', 'none']
            width = sips_value(src, 'pixelWidth')
            if width.isdigit() and int(width) > MAX_WIDTH:
                args += ['-resize', str(MAX_WIDTH), '0']
            code, out = run(args + [str(src), '-o', str(target)])
            if code:
                raise Fehler('cwebp: ' + out)
            note = f'als WebP gesichert, {target.stat().st_size // 1024} KB' + (f', auf {MAX_WIDTH} px verkleinert' if '-resize' in args else '')
        elif ext in CONVERT[:4] or ext in KEEP:
            target = unique_image(base, ext)
            shutil.copyfile(src, target)
            note = 'unverändert übernommen' + ('' if ext in KEEP else ' (cwebp nicht gefunden)')
        else:
            raise Fehler(f'Bildformat {ext or "?"} wird nicht unterstützt (PNG, JPEG, HEIC, TIFF, WebP, GIF, SVG).')
    return dict(path=f'img/{target.name}', note=note)


def api_quit(_):
    print('Über den Knopf „Beenden“ beendet.', flush=True)
    stop_preview()
    threading.Timer(0.3, SERVER.shutdown).start()
    return dict(output='Blog-Editor beendet.')


SERVER = None
ROUTES = {'/api/quit': api_quit, '/api/bulk': api_bulk, '/api/posts': api_posts, '/api/post': api_post, '/api/save': api_save, '/api/delete': api_delete,
          '/api/render': api_render, '/api/build': api_build, '/api/preview': api_preview, '/api/git': api_git,
          '/api/commit': api_commit, '/api/upload': api_upload}


# ---------- Server ----------

class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def host_ok(self):
        return self.headers.get('Host') in (f'127.0.0.1:{PORT}', f'localhost:{PORT}')

    def send(self, code, body, ctype='application/json; charset=utf-8'):
        if isinstance(body, (dict, list)):
            body = json.dumps(body, ensure_ascii=False).encode()
        elif isinstance(body, str):
            body = body.encode()
        self.send_response(code)
        self.send_header('Content-Type', ctype)
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if not self.host_ok():
            return self.send(403, 'Falscher Host', 'text/plain; charset=utf-8')
        path = unquote(urlsplit(self.path).path)
        if path == '/version':
            return self.send(200, CODE_STAMP, 'text/plain; charset=utf-8')
        if path == '/':
            names = json.dumps({k: v.name for k, v in SITES.items()})
            return self.send(200, PAGE.replace('__TOKEN__', TOKEN).replace('__SITES__', names), 'text/html; charset=utf-8')
        m = re.match(r'/site/(\w+)/(.*)', path, re.S)
        if m and m.group(1) in SITES:
            CURRENT.site, rel = SITES[m.group(1)], m.group(2)
            base = site().public
            if rel.startswith('blog/img/'):
                base, rel = site().images, rel[len('blog/img/'):]
            f = (base / rel).resolve()
            if f.is_dir():
                f = f / 'index.html'
            if f.is_relative_to(base.resolve()) and f.is_file():
                return self.send(200, f.read_bytes(), mimetypes.guess_type(f.name)[0] or 'application/octet-stream')
        self.send(404, 'Nicht gefunden', 'text/plain; charset=utf-8')

    def do_POST(self):
        if not self.host_ok() or self.headers.get('X-Token') != TOKEN:
            return self.send(403, {'error': 'Zugriff verweigert (Editor neu laden)'})
        n = int(self.headers.get('Content-Length') or 0)
        if n > 60 * 1024 * 1024:
            return self.send(413, {'error': 'Datei zu groß (max. 60 MB)'})
        raw = self.rfile.read(n)
        route = urlsplit(self.path).path
        CURRENT.site = SITES.get(self.headers.get('X-Site') or '')
        if not CURRENT.site:
            return self.send(400, {'error': 'Unbekannte Website (Editor neu laden)'})
        try:
            if route == '/api/image':
                result = add_image(unquote(self.headers.get('X-Filename') or 'bild.png'), raw)
            elif route in ROUTES:
                result = ROUTES[route](json.loads(raw or b'{}'))
            else:
                return self.send(404, {'error': 'Unbekannte Aktion'})
            self.send(200, result)
        except Fehler as e:
            self.send(400, {'error': str(e)})
        except subprocess.TimeoutExpired as e:
            self.send(500, {'error': f'Zeitüberschreitung: {" ".join(map(str, e.cmd))}'})
        except Exception as e:
            traceback.print_exc()
            self.send(500, {'error': f'{type(e).__name__}: {e}'})


def main():
    global PORT, SERVER
    args = sys.argv[1:]
    if '--port' in args:
        PORT = int(args[args.index('--port') + 1])
    server = None
    for port in range(PORT, PORT + 10):
        try:
            server = ThreadingHTTPServer(('127.0.0.1', port), Handler)
            PORT = port
            break
        except OSError:
            continue
    if not server:
        sys.exit(f'Kein freier Port ab {PORT}')
    SERVER = server
    url = f'http://localhost:{PORT}/'
    print(f'Blog-Editor: {url}  (Strg-C beendet)')
    signal.signal(signal.SIGTERM, lambda *_: (_ for _ in ()).throw(KeyboardInterrupt))
    if '--ohne-browser' not in args:
        threading.Timer(0.3, webbrowser.open, [url]).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print('\nBeendet.')
    finally:
        stop_preview()


PAGE = r'''<!doctype html>
<html lang="de">
<head>
<meta charset="utf-8">
<title>Blog-Editor</title>
<link rel="icon" type="image/png" href="/site/twinpanes/icon.png?v=d">
<style>
:root{color-scheme:light dark;--bg:light-dark(#f6f1e6,#0b1f24);--panel:light-dark(#fffdf8,#0f282e);--ink:light-dark(#10282e,#efe9dc);--mute:light-dark(#4b6066,#a7bab7);--amb:#f2a922;--line:light-dark(#ddd6c6,#23393e);--sel:light-dark(#f3e4c2,#1d3d45);--red:light-dark(#b3261e,#ff6b5e);--warn:light-dark(#8a5a00,#f2a922)}
*{box-sizing:border-box}
html,body{height:100%;margin:0}
body{background:var(--bg);color:var(--ink);font:14px/1.45 system-ui,sans-serif;display:flex;flex-direction:column}
header{display:flex;align-items:center;gap:8px;padding:8px 12px;border-bottom:1px solid var(--line);flex-wrap:wrap}
.brand{font-weight:700;display:flex;align-items:center;gap:8px;margin-right:8px}.brand img{width:24px;height:24px}
.sp{flex:1}
button{font:inherit;padding:4px 10px;border:1px solid var(--line);background:var(--panel);color:var(--ink);border-radius:6px;cursor:pointer;white-space:nowrap}
button:hover:not(:disabled){border-color:var(--amb)}button:disabled{opacity:.45;cursor:default}
button.primary{background:var(--amb);border-color:var(--amb);color:#10282e;font-weight:600}
button.danger{color:var(--red);border-color:var(--red)}
button.upload{background:var(--red);border-color:var(--red);color:#fff;font-weight:600}
.check{display:inline-flex;align-items:center;gap:4px;color:var(--mute)}
.main{flex:1;display:grid;grid-template-columns:270px minmax(420px,1fr) minmax(380px,1fr);min-height:0}
aside{border-right:1px solid var(--line);display:flex;flex-direction:column;min-height:0}
aside .tools{padding:8px;display:flex;gap:6px}aside .tools input{flex:1;min-width:0}
#offen{padding:7px 12px;border-bottom:1px solid var(--line);background:var(--sel);font-size:13px}
#site{font-weight:600}
#list{overflow:auto;flex:1;margin:0;padding:0;list-style:none}
#list li{padding:8px 10px;border-bottom:1px solid var(--line);cursor:pointer}
#list li:hover{background:color-mix(in srgb,var(--sel) 50%,transparent)}#list li.active{background:var(--sel)}
#list .t{font-weight:600}#list .m{color:var(--mute);font-size:12px;display:flex;gap:6px;align-items:center;flex-wrap:wrap;margin-top:2px}
.badge{font-size:11px;font-weight:600;border:1px solid var(--line);border-radius:999px;padding:0 6px;text-transform:uppercase}
.badge.draft{border-color:var(--amb);color:var(--warn)}.badge.err{border-color:var(--red);color:var(--red)}
[hidden]{display:none!important}
#bulk{padding:16px 18px;overflow:auto;gap:14px}#bulk h2{margin:0;font-size:18px}
#bulk ul{margin:0;padding-left:18px;color:var(--mute)}#bulk .row{display:flex;gap:6px;align-items:center;flex-wrap:wrap}
#bulk .row input{flex:1;min-width:180px}#bulk h3{margin:6px 0 0;font-size:13px;color:var(--mute);text-transform:uppercase;letter-spacing:.05em}
.tagchip{border:1px solid var(--line);border-radius:999px;padding:1px 9px;font-size:13px;cursor:pointer;background:var(--panel)}
.tagchip:hover{border-color:var(--amb)}.tagchip small{color:var(--mute);margin-left:3px}.tagchip.rm:hover{border-color:var(--red);color:var(--red)}
.edit{display:flex;flex-direction:column;min-height:0;border-right:1px solid var(--line)}
.actions{display:flex;gap:6px;align-items:center;padding:8px 12px;border-bottom:1px solid var(--line)}
#state{color:var(--mute);font-size:12px}#state.dirty{color:var(--warn);font-weight:600}
.fields{display:grid;grid-template-columns:auto 1fr auto 1fr;gap:6px 10px;padding:10px 12px;align-items:center;border-bottom:1px solid var(--line)}
.fields label{color:var(--mute);font-size:12px;text-align:right}
.wide{grid-column:2 / -1}
.hint{grid-column:2 / -1;color:var(--mute);font-size:12px;margin-top:-4px}.hint.warn{color:var(--warn)}
.hint a{color:var(--ink);text-decoration:none;border:1px solid var(--line);border-radius:999px;padding:0 7px;margin:0 2px;cursor:pointer;display:inline-block}.hint a:hover{border-color:var(--amb)}
input,select,textarea{font:inherit;color:var(--ink);background:var(--panel);border:1px solid var(--line);border-radius:6px;padding:4px 6px;min-width:0}
input:focus,select:focus{outline:2px solid color-mix(in srgb,var(--amb) 60%,transparent);outline-offset:-1px}
.toolbar{display:flex;gap:4px;padding:6px 12px;border-bottom:1px solid var(--line);flex-wrap:wrap;align-items:center}
.toolbar button{padding:2px 8px;min-width:30px}.toolbar .sep{width:1px;height:18px;background:var(--line);margin:0 4px}
.toolbar select{max-width:170px}
#body{flex:1;resize:none;border:0;border-radius:0;padding:14px;font:14px/1.6 ui-monospace,Menlo,monospace;outline:none;background:var(--panel)}
#body.drop{outline:2px dashed var(--amb);outline-offset:-6px}
.prev{display:flex;flex-direction:column;min-height:0}
#warn{padding:7px 12px;border-bottom:1px solid var(--line);font-size:13px;color:var(--mute)}#warn.bad{color:var(--warn)}
#warn ul{margin:0;padding-left:18px}
iframe{flex:1;border:0;width:100%;background:var(--bg)}
.empty{padding:48px;color:var(--mute);text-align:center}
footer{border-top:1px solid var(--line);display:flex;flex-direction:column;max-height:32vh}
footer .head{display:flex;justify-content:space-between;padding:4px 12px;color:var(--mute);font-size:12px;cursor:pointer;user-select:none}
#log{margin:0;padding:4px 12px 10px;overflow:auto;font:12px/1.45 ui-monospace,Menlo,monospace;white-space:pre-wrap}
#log .e{color:var(--red)}#log .t{color:var(--mute)}
footer.zu #log{display:none}
.busy{cursor:progress}
</style>
</head>
<body>
<header>
  <span class="brand"><img src="/site/twinpanes/icon.png?v=d" alt="">Blog-Editor</span>
  <select id="site" title="Für welche Website du schreibst" aria-label="Website"></select>
  <button id="new" class="primary" title="Neuen Beitrag anlegen">Neuer Beitrag</button>
  <span class="sp"></span>
  <label class="check" title="Entwürfe in Seiten und Vorschau mit erzeugen (Committen und Hochladen erzeugen immer ohne Entwürfe)"><input type="checkbox" id="drafts" checked> Entwürfe mitnehmen</label>
  <button id="build" title="Blogseiten im Website-Ordner auf diesem Mac neu schreiben">Seiten erzeugen</button>
  <button id="preview" title="Seiten erzeugen und die Website-Vorschau im Browser öffnen">Vorschau öffnen</button>
  <button id="commit" title="Beiträge, Bilder und erzeugte Seiten committen und auf main pushen">Committen und pushen</button>
  <button id="quit" title="Editor und Vorschau beenden">Beenden</button>
  <button id="upload" class="upload">Hochladen …</button>
</header>
<div id="offen" hidden></div>
<div class="main">
  <aside>
    <div class="tools"><input id="q" type="search" placeholder="Suchen"></div>
    <ul id="list"></ul>
  </aside>
  <section class="edit" id="edit">
    <div class="actions">
      <button id="save" class="primary" title="⌘S">Sichern</button>
      <span id="state"></span><span class="sp"></span>
      <button id="dup" title="Kopie als neuen Entwurf mit heutigem Datum anlegen">Duplizieren</button>
      <button id="mktr" title="Fassung in der anderen Sprache anlegen und verknüpfen; Titel, Kurzfassung und Text werden zum Übersetzen übernommen">Übersetzung anlegen</button>
      <button id="del" class="danger">Löschen …</button>
    </div>
    <div class="fields">
      <label for="title">Titel</label><input id="title" class="wide" autocomplete="off">
      <label for="date">Datum</label><input id="date" type="date">
      <label for="lang" data-tp>Sprache</label><select id="lang" data-tp><option value="de">Deutsch</option><option value="en">Englisch</option></select>
      <label for="slug">Adresse</label><input id="slug" placeholder="aus dem Titel" autocomplete="off" spellcheck="false">
      <label for="draft">Entwurf</label><span><input id="draft" type="checkbox"> <span class="check">nur mit „Entwürfe mitnehmen“</span></span>
      <span></span><span class="hint" id="urlhint"></span>
      <label for="translation" data-tp>Übersetzung</label><select id="translation" class="wide" data-tp></select>
      <label for="tags">Themen</label><input id="tags" class="wide" placeholder="mit Komma getrennt, z. B. Beta, Funktionen" autocomplete="off">
      <span></span><span class="hint" id="taghint"></span>
      <label for="summary">Kurzfassung</label><input id="summary" class="wide" placeholder="ein bis zwei Sätze für Übersicht und Feed">
    </div>
    <div class="toolbar">
      <button data-md="h" title="Zwischenüberschrift"><b>H</b></button>
      <button data-md="b" title="Fett (⌘B)"><b>F</b></button>
      <button data-md="i" title="Kursiv (⌘I)"><i>K</i></button>
      <button data-md="link" title="Link (⌘K)">Link</button>
      <button data-md="code" title="Code im Text">`c`</button>
      <span class="sep"></span>
      <button data-md="ul" title="Aufzählung">• Liste</button>
      <button data-md="ol" title="Nummerierte Liste">1. Liste</button>
      <button data-md="quote" title="Zitat / Hinweis">❝</button>
      <button data-md="pre" title="Codeblock">{ }</button>
      <button data-md="hr" title="Trennlinie">—</button>
      <span class="sep"></span>
      <button id="addimg" title="Bild nach blog/img kopieren (als WebP) und einfügen; Bilder lassen sich auch ins Textfeld ziehen oder einsetzen">Bild hinzufügen …</button>
      <select id="images"><option value="">Vorhandenes Bild …</option></select>
      <input id="file" type="file" accept="image/*,.heic,.heif" multiple hidden>
    </div>
    <textarea id="body" spellcheck="true" placeholder="Text in Markdown. Bilder hierher ziehen oder einsetzen."></textarea>
  </section>
  <section class="edit" id="bulk" hidden>
    <h2 id="bulktitle"></h2>
    <ul id="bulklist"></ul>
    <h3>Themen hinzufügen</h3>
    <div class="row"><input id="bulkadd" placeholder="mit Komma getrennt" autocomplete="off"><button id="bulkaddbtn" class="primary">Allen hinzufügen</button></div>
    <div class="row" id="bulksugg"></div>
    <h3>Themen entfernen</h3>
    <div class="row" id="bulkrm"></div>
    <h3>Entwurf</h3>
    <div class="row"><button id="bulkdraft">Alle als Entwurf markieren</button><button id="bulkpub">Bei allen „Entwurf“ entfernen</button></div>
    <h3>Auswahl</h3>
    <div class="row"><button id="bulkclear">Auswahl aufheben</button><span class="check">⌘-Klick wählt einzeln, ⇧-Klick einen Bereich</span></div>
  </section>
  <section class="prev">
    <div id="warn"></div>
    <iframe id="frame" title="Vorschau"></iframe>
  </section>
</div>
<footer id="foot" class="zu"><div class="head" id="foothead"><span>Protokoll</span><span id="footstate">einblenden</span></div><pre id="log"></pre></footer>
<script>
const TOKEN = '__TOKEN__', SITES = __SITES__;
let site = localStorage.getItem('site'); if (!SITES[site]) site = 'twinpanes';
const $ = id => document.getElementById(id);
let selected = new Set(), anchor = null;
let posts = [], images = [], git = [], cur = null, dirty = false, slugAuto = false, timer = null;

async function api(path, data) {
  const r = await fetch(path, {method: 'POST', headers: {'X-Token': TOKEN, 'X-Site': site, 'Content-Type': 'application/json'}, body: JSON.stringify(data || {})});
  if (r.status === 403 && !dirty) { location.reload(); return new Promise(() => {}); }  // Editor wurde neu gestartet, Seite ist veraltet
  if (r.status === 403) throw new Error('Der Editor wurde neu gestartet. Kopiere deinen ungesicherten Text und lade die Seite dann neu (⌘R).');
  const j = await r.json().catch(() => ({error: 'Antwort unlesbar (' + r.status + ')'}));
  if (!r.ok || j.error) throw new Error(j.error || r.status);
  if (j.git) setGit(j.git);
  return j;
}
function log(text, err) {
  const el = $('log'), line = document.createElement('div');
  line.innerHTML = '<span class="t">' + new Date().toLocaleTimeString('de-DE') + '</span> ';
  line.append(document.createTextNode(text));
  if (err) line.className = 'e';
  el.append(line); el.scrollTop = el.scrollHeight;
  $('foot').classList.remove('zu'); $('footstate').textContent = 'ausblenden';
}
function draftNote() {
  const d = posts.filter(p => p.draft);
  return d.length ? `\n\nNICHT dabei, weil als Entwurf markiert (Haken „Entwurf“ entfernen und sichern, um sie zu veröffentlichen):\n` +
    d.map(p => `• ${fmtDate(p.date)} ${p.title} (${p.lang})`).join('\n') : '';
}
function fail(e) { log(e.message, true); alert(e.message); }
async function busy(btn, label, fn) {
  const old = btn.textContent; btn.disabled = true; btn.textContent = label; document.body.classList.add('busy');
  try { return await fn(); } catch (e) { fail(e); } finally {
    btn.disabled = false; btn.textContent = old; document.body.classList.remove('busy');
    setGit(git);  // sonst stünde wieder die Zahl von vor dem Klick auf dem Knopf
  }
}
function slugify(s) {
  s = s.toLowerCase().replace(/ä/g, 'ae').replace(/ö/g, 'oe').replace(/ü/g, 'ue').replace(/ß/g, 'ss');
  return s.normalize('NFKD').replace(/[̀-ͯ]/g, '').replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '');
}
const esc = s => String(s ?? '').replace(/[&<>"]/g, c => ({'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;'}[c]));
function fmtDate(d) { const m = /^(\d{4})-(\d\d)-(\d\d)$/.exec(d || ''); return m ? `${+m[3]}.${+m[2]}.${m[1]}` : (d || '–'); }

function showSite() {
  $('site').innerHTML = Object.entries(SITES).map(([k, n]) => `<option value="${k}">${n}</option>`).join('');
  $('site').value = site;
  const tp = site === 'twinpanes';
  document.querySelectorAll('[data-tp]').forEach(el => el.hidden = !tp);
  $('commit').hidden = $('mktr').hidden = !tp;
  $('upload').textContent = `Auf ${SITES[site]} hochladen …`;
  $('upload').title = `Ganze Website auf ${SITES[site]} ersetzen (mit Rückfrage)`;
}
function showOffen(list) {
  const el = $('offen');
  el.hidden = !list.length;
  el.textContent = list.length ? `Noch nicht auf clodius.de angerissen: ${list.map(t => `„${t}“`).join(', ')}. ` +
    (site === 'clodius' ? 'Kommt beim nächsten Hochladen mit, sobald der Beitrag auf twinpanes.com online ist.'
      : 'Erst hier hochladen, dann oben zu clodius.de wechseln und dort hochladen.') : '';
}
function clearEditor() {
  cur = null; dirty = false; selected.clear(); anchor = null; clearTimeout(timer); hideBulk();
  $('frame').srcdoc = ''; $('warn').className = ''; $('warn').textContent = '';
  for (const id of ['title', 'date', 'slug', 'summary', 'tags', 'body']) $(id).value = '';
  showEditor(false); $('state').textContent = ''; $('urlhint').textContent = ''; $('taghint').textContent = '';
}
$('site').onchange = () => {
  if (!leaveOk()) { $('site').value = site; return; }
  site = $('site').value; localStorage.setItem('site', site);
  clearEditor(); $('q').value = ''; showSite(); refresh().catch(fail);
};

async function refresh() {
  const j = await api('/api/posts');
  posts = j.posts; images = j.images; showOffen(j.offen);
  renderList(); fillImages(); if (cur) { fillTranslations(); fillTagHint(); }
  if (!j.cwebp) log('Hinweis: cwebp nicht gefunden, Bilder werden unverändert übernommen (brew install webp).');
}
function setGit(list) {
  git = list;
  $('commit').textContent = 'Committen und pushen' + (git.length ? ` (${git.length})` : '');
  $('commit').title = git.length ? 'Nicht committet:\n' + git.join('\n') : 'Keine offenen Änderungen in blog/ und den erzeugten Seiten';
}
function renderList() {
  const q = $('q').value.trim().toLowerCase();
  $('list').innerHTML = '';
  for (const p of posts) {
    if (q && !`${p.title} ${p.slug} ${p.summary || ''}`.toLowerCase().includes(q)) continue;
    const li = document.createElement('li');
    if (selected.size > 1 ? selected.has(p.file) : cur && cur.file === p.file) li.className = 'active';
    const tr = p.translation ? '<span title="verknüpft mit ' + esc(p.translation) + '">⇄</span>' : '';
    li.dataset.file = p.file;
    li.innerHTML = `<div class="t">${esc(p.title)}</div><div class="m">${fmtDate(p.date)} <span class="badge">${esc(p.lang)}</span>${tr}` +
      (p.draft ? '<span class="badge draft">Entwurf</span>' : '') + (p.error ? `<span class="badge err" title="${esc(p.error)}">Fehler</span>` : '') + '</div>';
    li.onclick = e => p.error ? alert(p.error) : listClick(p.file, e);
    $('list').append(li);
  }
  if (!$('list').children.length) $('list').innerHTML = posts.length ? '<li class="empty">Nichts gefunden</li>' : `<li class="empty">Noch keine Beiträge für ${SITES[site]}. Klick oben auf „Neuer Beitrag“.</li>`;
}
function visibleFiles() { return [...$('list').querySelectorAll('li[data-file]')].map(li => li.dataset.file); }
function listClick(file, e) {
  if (e.metaKey || e.ctrlKey || e.shiftKey) {
    if (!(selected.size > 1) && !leaveOk()) return;
    if (!selected.size && cur && cur.file) selected.add(cur.file);
    if (e.shiftKey && anchor) {
      const vis = visibleFiles(), a = vis.indexOf(anchor), b = vis.indexOf(file);
      if (a >= 0 && b >= 0) for (const f of vis.slice(Math.min(a, b), Math.max(a, b) + 1)) selected.add(f);
    } else {
      selected.has(file) ? selected.delete(file) : selected.add(file);
      anchor = file;
    }
    if (selected.size > 1) return showBulk();
    const only = [...selected][0];
    selected.clear();
    if (only) { dirty = false; openPost(only); }
    return;
  }
  anchor = file;
  if (selected.size > 1) { selected.clear(); dirty = false; }
  openPost(file);
}
function showBulk() {
  cur = null; dirty = false;
  $('edit').hidden = true; $('bulk').hidden = false;
  const list = posts.filter(p => selected.has(p.file));
  $('bulktitle').textContent = `${list.length} Beiträge ausgewählt`;
  $('bulklist').innerHTML = list.map(p => `<li>${fmtDate(p.date)} · ${esc(p.title)} (${esc(p.lang)})${p.draft ? ' · Entwurf' : ''}</li>`).join('');
  const inSel = new Map(), langs = new Set(list.map(p => p.lang)), all = new Map();
  for (const p of list) for (const x of tagList(p.tags)) { const k = x.toLowerCase(); inSel.set(k, [x, (inSel.get(k) || [x, 0])[1] + 1]); }
  for (const p of posts) if (langs.has(p.lang)) for (const x of tagList(p.tags)) all.set(x.toLowerCase(), x);
  const byName = (a, b) => a.localeCompare(b, 'de');
  $('bulkrm').innerHTML = inSel.size ? [...inSel.values()].sort((a, b) => byName(a[0], b[0])).map(([x, n]) => `<span class="tagchip rm" data-tag="${esc(x)}" title="bei allen ausgewählten entfernen">${esc(x)}<small>${n}</small> ×</span>`).join('') : '<span class="check">Die Auswahl hat keine Themen.</span>';
  $('bulksugg').innerHTML = all.size ? '<span class="check">Vorhanden:</span>' + [...all.values()].sort(byName).map(x => `<span class="tagchip" data-tag="${esc(x)}">${esc(x)}</span>`).join('') : '';
  $('bulksugg').querySelectorAll('[data-tag]').forEach(c => c.onclick = () => { $('bulkadd').value = [...tagList($('bulkadd').value), c.dataset.tag].join(', '); });
  $('bulkrm').querySelectorAll('[data-tag]').forEach(c => c.onclick = () => bulk({remove_tags: [c.dataset.tag]}, `Thema „${c.dataset.tag}“ entfernt`));
  $('frame').srcdoc = ''; $('warn').className = ''; $('warn').textContent = 'Mehrere Beiträge ausgewählt, keine Vorschau.';
  renderList();
}
function hideBulk() { $('bulk').hidden = true; $('edit').hidden = false; }
async function bulk(change, what) {
  try {
    const j = await api('/api/bulk', Object.assign({files: [...selected]}, change));
    log(`${what}: ${j.changed.length} von ${selected.size} Beiträgen geändert` + (j.changed.length ? ' (' + j.changed.join(', ') + ')' : ''));
    await refresh();
    showBulk();
  } catch (e) { fail(e); }
}
function fillImages() {
  $('images').innerHTML = '<option value="">Vorhandenes Bild …</option>' + images.map(n => `<option>${esc(n)}</option>`).join('');
}
function fillTranslations() {
  const sel = $('translation'), lang = $('lang').value, want = cur.translation || '';
  const others = posts.filter(p => !p.error && p.lang && p.lang !== lang && p.file !== cur.file);
  sel.innerHTML = '<option value="">(keine)</option>' + others.map(p => {
    const taken = p.translation && p.translation !== cur.slug ? ` (zurzeit mit ${p.translation} verknüpft)` : '';
    return `<option value="${esc(p.slug)}">${fmtDate(p.date)} · ${esc(p.title)}${esc(taken)}</option>`;
  }).join('');
  if (want && !others.some(p => p.slug === want)) sel.insertAdjacentHTML('beforeend', `<option value="${esc(want)}">fehlt: ${esc(want)}</option>`);
  sel.value = want;
}
function leaveOk() { return !dirty || confirm(`Ungesicherte Änderungen an „${$('title').value || 'neuer Beitrag'}“ verwerfen?`); }
async function openPost(file) {
  if (!leaveOk()) return;
  try {
    const p = await api('/api/post', {file});
    if (selected.size > 1) return;  // inzwischen Mehrfachauswahl
    load(p);
  } catch (e) { fail(e); }
}
function load(p) {
  hideBulk();
  cur = p;
  $('title').value = p.title; $('date').value = p.date; $('lang').value = p.lang || 'de';
  $('slug').value = p.file ? p.slug : slugify(p.title || ''); $('summary').value = p.summary || ''; $('draft').checked = !!p.draft;
  $('body').value = p.body || ''; $('tags').value = p.tags || '';
  slugAuto = !p.file;
  fillTranslations(); fillTagHint();
  setDirty(false); renderList(); updateHint(); showEditor(true); render();
  $('body').setSelectionRange(0, 0); $('body').scrollTop = 0;
  (p.file ? $('body') : $('title')).focus();
}
function showEditor(on) {
  for (const id of ['save', 'dup', 'mktr', 'del']) $(id).disabled = !on;
  $('body').placeholder = on ? 'Text in Markdown. Bilder hierher ziehen oder einsetzen.'
    : 'Noch kein Beitrag geöffnet.\n\nKlick oben auf „Neuer Beitrag“ oder links auf einen vorhandenen, dann kannst du hier schreiben.';
  document.querySelectorAll('.fields input, .fields select, .toolbar button, .toolbar select, #body').forEach(el => el.disabled = !on);
}
function collect() {
  return {file: cur.file || null, title: $('title').value, date: $('date').value, lang: $('lang').value, slug: $('slug').value.trim(),
          summary: $('summary').value, tags: $('tags').value, translation: $('translation').value, draft: $('draft').checked, body: $('body').value};
}
function setDirty(on) {
  dirty = on;
  const s = $('state');
  s.className = on ? 'dirty' : '';
  s.textContent = on ? 'ungesichert' : (cur && cur.file ? 'gesichert · blog/posts/' + cur.file : 'neu, noch nicht gesichert');
  $('mktr').disabled = !cur || !cur.file || !!cur.translation;
  $('del').disabled = !cur || !cur.file;
  $('dup').disabled = !cur || !cur.file;
}
function updateHint() {
  const slug = $('slug').value.trim() || slugify($('title').value);
  const h = $('urlhint');
  if (cur && cur.file && !cur.draft && slug !== cur.slug) {
    h.className = 'hint warn'; h.textContent = `Neue Adresse ${SITES[site]}/blog/${slug} – bisherige Links auf /blog/${cur.slug} gehen dann ins Leere.`;
  } else {
    h.className = 'hint'; h.textContent = `${SITES[site]}/blog/${slug || '…'}  ·  Datei blog/posts/${$('date').value || 'JJJJ-MM-TT'}-${slug || '…'}.md`;
  }
}
function tagList(s) { return (s || '').split(',').map(x => x.trim()).filter(Boolean); }
function fillTagHint() {
  if (!cur) return;
  const have = new Set(tagList($('tags').value).map(x => x.toLowerCase()));
  const all = new Map();
  for (const p of posts) if (p.lang === $('lang').value) for (const x of tagList(p.tags)) all.set(x.toLowerCase(), x);
  const offer = [...all.values()].filter(x => !have.has(x.toLowerCase())).sort((a, b) => a.localeCompare(b, 'de'));
  const h = $('taghint');
  h.innerHTML = offer.length ? 'Vorhanden: ' + offer.map(x => `<a data-tag="${esc(x)}">${esc(x)}</a>`).join('') : '';
  h.querySelectorAll('a').forEach(a => a.onclick = () => {
    $('tags').value = [...tagList($('tags').value), a.dataset.tag].join(', ');
    changed(); fillTagHint();
  });
}
function changed() { setDirty(true); updateHint(); clearTimeout(timer); timer = setTimeout(render, 250); }
async function render() {
  if (!cur) return;
  const frame = $('frame');
  const y = frame.contentWindow ? frame.contentWindow.scrollY : 0;
  try {
    const j = await api('/api/render', collect());
    frame.onload = () => frame.contentWindow.scrollTo(0, y);
    frame.srcdoc = j.html;
    const w = $('warn');
    w.className = j.warnings.length ? 'bad' : '';
    w.innerHTML = j.warnings.length ? '<ul>' + j.warnings.map(x => `<li>${esc(x)}</li>`).join('') + '</ul>' : 'Keine Hinweise.';
  } catch (e) { $('warn').className = 'bad'; $('warn').textContent = e.message; }
}
async function save() {
  if (!cur) return false;
  try {
    const j = await api('/api/save', collect());
    log('Gesichert: blog/posts/' + j.file + (j.changed.length ? ' · Verknüpfung angepasst in ' + j.changed.join(', ') : ''));
    Object.assign(cur, collect(), {file: j.file, slug: j.slug});
    $('slug').value = j.slug; slugAuto = false;
    setDirty(false); updateHint();
    await refresh();
    return true;
  } catch (e) { fail(e); return false; }
}
function newPost() {
  if (!leaveOk()) return;
  load({file: null, title: '', date: new Date().toLocaleDateString('sv-SE'), lang: 'de', summary: '', slug: '', translation: '', draft: true, body: ''});
}
async function makeTranslation() {
  if (dirty && !(await save())) return;
  const lang = cur.lang === 'de' ? 'en' : 'de';
  log(`Neue ${lang === 'en' ? 'englische' : 'deutsche'} Fassung zu „${cur.title}“: Titel, Kurzfassung und Text sind zum Übersetzen übernommen, die Verknüpfung wird beim Sichern eingetragen.`);
  load({file: null, title: cur.title, date: cur.date, lang, summary: cur.summary || '', slug: '', translation: cur.slug, tags: '', draft: true, body: cur.body || ''});
  setDirty(true);
}
async function duplicate() {
  if (dirty && !(await save())) return;
  log(`Kopie von „${cur.title}“ angelegt, noch nicht gesichert.`);
  load({file: null, title: cur.title + (cur.lang === 'en' ? ' (copy)' : ' (Kopie)'), date: new Date().toLocaleDateString('sv-SE'), lang: cur.lang,
        summary: cur.summary || '', slug: '', translation: '', tags: cur.tags || '', draft: true, body: cur.body || ''});
  setDirty(true);
}
async function del() {
  if (!confirm(`„${cur.title}“ löschen?\n\nDie Datei blog/posts/${cur.file} kommt in den Papierkorb. Bilder bleiben liegen.`)) return;
  try {
    const j = await api('/api/delete', {file: cur.file});
    log('In den Papierkorb: ' + j.trash + (j.changed.length ? ' · Verknüpfung entfernt in ' + j.changed.join(', ') : ''));
    clearEditor();
    await refresh();
  } catch (e) { fail(e); }
}

// ---------- Markdown-Werkzeuge ----------
function put(text, selFrom, selTo, start, end) {
  const t = $('body');
  t.focus();
  start = start ?? t.selectionStart; end = end ?? t.selectionEnd;
  t.setSelectionRange(start, end);
  if (!document.execCommand('insertText', false, text)) { t.setRangeText(text, start, end, 'end'); changed(); }
  if (selFrom != null) t.setSelectionRange(start + selFrom, start + selTo);
}
function wrap(a, b, ph) {
  const t = $('body'), sel = t.value.slice(t.selectionStart, t.selectionEnd) || ph;
  put(a + sel + b, a.length, a.length + sel.length);
}
function lines(fn) {
  const t = $('body'), v = t.value;
  const s = v.lastIndexOf('\n', t.selectionStart - 1) + 1;
  let e = v.indexOf('\n', Math.max(t.selectionEnd - (t.selectionEnd > t.selectionStart ? 1 : 0), s)); if (e < 0) e = v.length;
  const out = v.slice(s, e).split('\n').map(fn).join('\n');
  put(out, out.length, out.length, s, e);
}
function block(text, sel0, sel1) {
  const t = $('body'), v = t.value, s = t.selectionStart;
  const pre = s === 0 ? '' : v.slice(0, s).endsWith('\n\n') ? '' : v.slice(0, s).endsWith('\n') ? '\n' : '\n\n';
  const post = v.slice(t.selectionEnd).startsWith('\n') ? '\n' : '\n\n';
  put(pre + text + post, pre.length + sel0, pre.length + sel1);
}
const MD = {
  h: () => lines(l => '## ' + l.replace(/^#+\s*/, '')),
  b: () => wrap('**', '**', 'fett'),
  i: () => wrap('*', '*', 'kursiv'),
  code: () => wrap('`', '`', 'Code'),
  link: () => { const url = prompt('Adresse des Links:', 'https://'); if (url) wrap('[', `](${url.trim()})`, 'Linktext'); },
  ul: () => lines(l => '- ' + l.replace(/^\s*([-*]|\d+\.)\s+/, '')),
  ol: (n = 0) => lines(l => `${++n}. ` + l.replace(/^\s*([-*]|\d+\.)\s+/, '')),
  quote: () => lines(l => '> ' + l.replace(/^>\s?/, '')),
  pre: () => { const t = $('body'), sel = t.value.slice(t.selectionStart, t.selectionEnd) || 'Code'; block('```\n' + sel + '\n```', 4, 4 + sel.length); },
  hr: () => block('---', 3, 3),
};
function insertImage(path) { block(`![Beschreibung](${path})`, 2, 14); }
async function uploadFiles(files) {
  for (const f of files) {
    if (!(f.type.startsWith('image/') || /\.(heic|heif)$/i.test(f.name))) { log('Kein Bild, übersprungen: ' + f.name, true); continue; }
    log('Bild wird übernommen: ' + (f.name || 'eingesetztes Bild'));
    try {
      const r = await fetch('/api/image', {method: 'POST', headers: {'X-Token': TOKEN, 'X-Site': site, 'X-Filename': encodeURIComponent(f.name || 'bild.png')}, body: f});
      const j = await r.json();
      if (!r.ok || j.error) throw new Error(j.error || r.status);
      log(`blog/${j.path}: ${j.note}`);
      insertImage(j.path);
    } catch (e) { fail(e); }
  }
  await refresh();
}

// ---------- Ereignisse ----------
for (const id of ['title', 'date', 'summary', 'tags', 'body']) $(id).addEventListener('input', changed);
$('tags').addEventListener('change', fillTagHint);
$('title').addEventListener('input', () => { if (slugAuto) $('slug').value = slugify($('title').value); updateHint(); });
$('slug').addEventListener('input', () => { slugAuto = false; changed(); });
$('lang').addEventListener('change', () => { cur.translation = ''; fillTranslations(); fillTagHint(); changed(); });
$('translation').addEventListener('change', () => { cur.translation = $('translation').value; changed(); });
$('draft').addEventListener('change', changed);
$('q').addEventListener('input', renderList);
$('new').onclick = () => { if (selected.size > 1) { selected.clear(); dirty = false; } newPost(); };
$('bulkaddbtn').onclick = () => { const v = $('bulkadd').value.trim(); if (v) { bulk({add_tags: v}, `Themen „${v}“ hinzugefügt`); $('bulkadd').value = ''; } };
$('bulkadd').addEventListener('keydown', e => { if (e.key === 'Enter') $('bulkaddbtn').click(); });
$('bulkdraft').onclick = () => bulk({draft: true}, 'Als Entwurf markiert');
$('bulkpub').onclick = () => bulk({draft: false}, '„Entwurf“ entfernt');
$('bulkclear').onclick = () => { selected.clear(); hideBulk(); showEditor(false); $('warn').textContent = ''; renderList(); };
$('save').onclick = save;
$('mktr').onclick = makeTranslation;
$('dup').onclick = duplicate;
$('del').onclick = del;
document.querySelectorAll('[data-md]').forEach(b => b.onclick = () => MD[b.dataset.md]());
$('addimg').onclick = () => $('file').click();
$('file').onchange = () => { uploadFiles([...$('file').files]); $('file').value = ''; };
$('images').onchange = () => { if ($('images').value) insertImage('img/' + $('images').value); $('images').value = ''; };
const body = $('body');
body.addEventListener('dragover', e => { if (e.dataTransfer.types.includes('Files')) { e.preventDefault(); body.classList.add('drop'); } });
body.addEventListener('dragleave', () => body.classList.remove('drop'));
body.addEventListener('drop', e => { body.classList.remove('drop'); if (e.dataTransfer.files.length) { e.preventDefault(); uploadFiles([...e.dataTransfer.files]); } });
body.addEventListener('paste', e => { const f = [...e.clipboardData.files]; if (f.length) { e.preventDefault(); uploadFiles(f); } });
document.addEventListener('keydown', e => {
  if (!(e.metaKey || e.ctrlKey) || e.altKey) return;
  const k = e.key.toLowerCase();
  if (k === 's') { e.preventDefault(); save(); }
  else if (document.activeElement === body && ['b', 'i', 'k'].includes(k)) { e.preventDefault(); MD[{b: 'b', i: 'i', k: 'link'}[k]](); }
});
window.addEventListener('beforeunload', e => { if (dirty) e.preventDefault(); });
$('foothead').onclick = () => { const z = $('foot').classList.toggle('zu'); $('footstate').textContent = z ? 'einblenden' : 'ausblenden'; };

$('build').onclick = () => busy($('build'), 'Erzeuge …', async () => {
  if (dirty && !(await save())) return;
  const j = await api('/api/build', {drafts: $('drafts').checked});
  log(j.output);
});
$('preview').onclick = () => busy($('preview'), 'Starte …', async () => {
  if (dirty && !(await save())) return;
  const drafts = $('drafts').checked;
  const path = cur && cur.file && (!cur.draft || drafts) ? `blog/${cur.slug}${site === 'clodius' ? '' : '.html'}` : (site === 'twinpanes' && cur && cur.lang === 'de' ? 'de/blog/' : 'blog/');
  const j = await api('/api/preview', {drafts, path});
  log(j.output);
});
$('commit').onclick = () => busy($('commit'), 'Pushe …', async () => {
  if (dirty && !(await save())) return;
  await api('/api/git');
  const def = 'Blog: ' + (cur && cur.title ? cur.title : 'Beiträge aktualisiert');
  const msg = prompt('Seiten werden ohne Entwürfe neu erzeugt, dann werden blog/ und die erzeugten Seiten committet und auf main gepusht.\n\n' +
    (git.length ? 'Offen:\n' + git.slice(0, 12).join('\n') + (git.length > 12 ? `\n… und ${git.length - 12} weitere` : '') : 'Zurzeit keine Änderungen.') +
    draftNote() + '\n\nCommit-Nachricht:', def);
  if (!msg) return;
  const j = await api('/api/commit', {message: msg});
  log(j.output);
});
$('upload').onclick = () => busy($('upload'), 'Lädt hoch …', async () => {
  if (dirty && !(await save())) return;
  await api('/api/git');
  const warnGit = git.length ? `\n\nAchtung: ${git.length} Änderung(en) sind noch nicht committet.` : '';
  const ziel = site;
  if (!confirm(`Website auf ${SITES[ziel]} hochladen?\n\nDie Seiten werden ohne Entwürfe neu erzeugt. Danach werden ALLE Dateien der Live-Seite durch den Stand auf diesem Mac ersetzt.` + warnGit + draftNote())) return;
  if (!confirm(`Wirklich jetzt auf ${SITES[ziel]} hochladen? Das ist sofort öffentlich.`)) return;
  log('Hochladen gestartet …');
  const j = await api('/api/upload', {confirm: 'hochladen', site: ziel});
  log(j.output);
  if (posts.some(p => p.draft)) log('Nicht hochgeladen (Entwurf): ' + posts.filter(p => p.draft).map(p => p.title).join(', '));
  await refresh();
});

$('quit').onclick = async () => {
  if (dirty && !confirm('Ungesicherte Änderungen verwerfen und beenden?')) return;
  try { await api('/api/quit'); } catch (e) {}
  dirty = false;
  document.body.innerHTML = '<p class="empty">Blog-Editor beendet. Neu starten über den Kurzbefehl „Blog-Editor“ oder python3 -I scripts/blog-editor.py.</p>';
};
showEditor(false); showSite();
refresh().catch(fail);
</script>
</body>
</html>
'''

if __name__ == '__main__':
    main()
