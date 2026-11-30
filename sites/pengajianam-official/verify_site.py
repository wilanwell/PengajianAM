"""Content, navigation and unchanged-auth checks for the official site."""
from pathlib import Path
from html.parser import HTMLParser
import re, json, hashlib, zipfile, base64
from urllib.parse import urlsplit, unquote

HERE = Path(__file__).resolve().parent
DIST = HERE / 'dist'
ROOT = HERE.parents[1]
OLD = ROOT / 'sites/pengajianam-legal/dist'

class Document(HTMLParser):
    def __init__(self, source):
        super().__init__(); self.links=[]; self.ids=[]; self.text=[]; self.h1=0
        self.feed(source)
    def handle_starttag(self, tag, attrs):
        a=dict(attrs)
        if tag == 'h1': self.h1+=1
        if 'id' in a: self.ids.append(a['id'])
        if tag in ['a','link','img']:
            key='src' if tag=='img' else 'href'
            if a.get(key): self.links.append(a[key])
    def handle_data(self, text): self.text.append(text)

def content(source):
    part = re.search(r'<article[^>]*>([\s\S]*?)</article>', source).group(1)
    return ' '.join(' '.join(Document(part).text).split())

docs={p.name:Document(p.read_text(encoding='utf-8')) for p in DIST.glob('*.html')}
checks=[]
for name,d in docs.items():
    assert d.h1==1, (name, d.h1)
    assert len(d.ids)==len(set(d.ids)), name
    for link in d.links:
        u=urlsplit(link)
        if u.scheme or u.netloc: continue
        path=unquote(u.path).lstrip('/') or ('index.html' if u.path=='/' else name)
        if u.fragment:
            docname=path if path.endswith('.html') else path+'.html'
            assert docname in docs and u.fragment in docs[docname].ids, (name,link)
        if path:
            target=DIST/path
            if path==name: continue
            assert target.is_file() or target.with_suffix('.html').is_file(), (name,link)
    checks.append(f'{name}: one H1, unique anchors, internal links/assets resolved')
for name in ['privacy-policy.html','delete-account.html']:
    assert content((OLD/name).read_text(encoding='utf-8'))==content((DIST/name).read_text(encoding='utf-8')), name
    checks.append(f'{name}: original policy content preserved exactly after whitespace normalization')
assert len(re.findall(r'<section class="article-section">',(DIST/'terms-of-use.html').read_text(encoding='utf-8')))==13
checks.append('terms-of-use.html: all 13 in-app sections included')
for name,expected in json.loads((HERE/'existing-auth-baseline.json').read_text()).items():
    assert hashlib.sha256((OLD/name).read_bytes()).hexdigest()==expected, name
checks.append('Old email confirmation HTML, JS and verified App Links certificates unchanged')
callback = (DIST/'email-confirmed.html').read_text(encoding='utf-8')
assert 'chatgpt.site' not in callback
assert '/email-confirmed' not in (DIST/'_redirects').read_text()
initial = re.search(r'<script>([\s\S]*?)</script>', callback).group(1)
digest = base64.b64encode(hashlib.sha256(initial.encode()).digest()).decode()
assert "'sha256-" + digest + "'" in (DIST/'_headers').read_text()
assert (DIST/'.well-known/assetlinks.json').read_bytes() == (OLD/'.well-known/assetlinks.json').read_bytes()
checks.append('New callback has Cloudflare fallback, matching script CSP hash and Play certificate association')
with zipfile.ZipFile(HERE/'cloudflare-pages.zip','w',zipfile.ZIP_DEFLATED) as z:
    for p in sorted(DIST.rglob('*')):
        if p.is_file(): z.write(p,p.relative_to(DIST).as_posix())
    assert 'index.html' in z.namelist()
    assert all((not p.startswith('.') or p == '.well-known/assetlinks.json') and not p.endswith('.py') for p in z.namelist())
checks.append('Cloudflare upload ZIP contains only public site assets, rooted at index.html')
(HERE/'verification.json').write_text(json.dumps({'checks':checks,'status':'passed'},indent=2)+'\n')
print('\n'.join(checks))
