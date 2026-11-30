"""Build the public, static Cloudflare Pages site. No credentials or app data."""
from pathlib import Path
import re, html, shutil, hashlib, json, base64

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
DIST = HERE / 'dist'
OLD = ROOT / 'sites/pengajianam-legal/dist'
DIST.mkdir(exist_ok=True)
(DIST / 'assets').mkdir(exist_ok=True)
shutil.copyfile(ROOT / 'release/google-play/graphics/app-icon-512.png', DIST / 'assets/logo.png')
for name in ['01-utama', '03-kuiz', '05-buku-kesilapan', '06-analitik']:
    shutil.copyfile(ROOT / f'release/google-play/graphics/screenshots/{name}.png', DIST / f'assets/{name}.png')

APP = 'Pengajian AM STPM Objektif'
MAIL = 'joelwelljoelwaltervia@gmail.com'
PLAY = 'https://play.google.com/store/apps/details?id=com.welljoel.pengajian_am_stpm_objektif'
CALLBACK = 'https://pengajianam-stpm.pages.dev/email-confirmed'

def header():
    return '''<a class="skip-link" href="#main">Langkau ke kandungan</a>
<header class="site-header"><div class="wrap header-inner"><a class="brand" href="/" aria-label="Pengajian AM STPM Objektif — Utama"><img src="/assets/logo.png" alt="" width="48" height="48"><span>Pengajian AM<span class="brand-sub">STPM OBJEKTIF</span></span></a><nav aria-label="Navigasi utama"><a href="/#cara-belajar">Cara belajar</a><a href="/#pratonton">Pratonton</a><a href="/#bantuan">Bantuan</a><a class="nav-cta" href="''' + PLAY + '''">Google Play <span aria-hidden="true">↗</span></a></nav></div></header>'''

def footer():
    return f'''<footer class="site-footer"><div class="wrap footer-top"><div><a class="brand" href="/"><img src="/assets/logo.png" alt="" width="44" height="44"><span>Pengajian AM<span class="brand-sub">STPM OBJEKTIF</span></span></a><p>Latihan kecil. Persediaan yang lebih terarah.</p></div><nav aria-label="Maklumat aplikasi"><a href="/privacy-policy">Dasar Privasi</a><a href="/terms-of-use">Terma Penggunaan</a><a href="/delete-account">Padam Akaun</a><a href="mailto:{MAIL}">Hubungi kami</a></nav></div><div class="wrap footer-bottom"><p>© 2026 Welljoel Ali @ Walter</p><p>Aplikasi latihan bebas. Tidak diterbitkan atau disahkan oleh MPM.</p></div></footer>'''

def page(name, title, description, content):
    out = f'''<!doctype html><html lang="ms"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta name="description" content="{html.escape(description)}"><meta name="theme-color" content="#123A72"><meta name="referrer" content="no-referrer"><title>{html.escape(title)} | {APP}</title><link rel="icon" type="image/png" href="/assets/logo.png"><link rel="stylesheet" href="/styles.css"></head><body>{header()}<main id="main">{content}</main>{footer()}</body></html>'''
    (DIST / name).write_text(out, encoding='utf-8')

page('index.html', 'Latih kefahaman, satu soalan pada satu masa', 'Latihan Pengajian Am STPM mengikut semester, Buku Kesilapan dan kemajuan pembelajaran. Kenali aplikasi, baca dasar privasi dan dapatkan bantuan.', f'''
<section class="hero"><div class="wrap hero-grid"><div class="hero-copy"><p class="eyebrow"><span class="dot"></span> UNTUK ULANG KAJI PENGAJIAN AM STPM</p><h1>Faham melalui soalan.<br><em>Belajar daripada kesilapan.</em></h1><p class="lead">Buka satu topik, jawab kuiz dan fahami jawapannya. Kemudian ulang semula perkara yang masih belum dikuasai — mengikut rentak anda sendiri.</p><div class="actions"><a class="button button-primary" href="{PLAY}">Lihat di Google Play <span aria-hidden="true">↗</span></a><a class="text-link" href="#cara-belajar">Kenali aplikasi <span aria-hidden="true">↓</span></a></div><p class="availability">Android · Percuma · Kini dalam Closed testing.<br>Akses Google Play tertakluk kepada penyertaan sebagai penguji.</p><div class="hero-facts"><div><strong>3</strong><span>semester</span></div><div><strong>13</strong><span>topik latihan</span></div><div><strong>340</strong><span>soalan asal</span></div></div></div><figure class="hero-visual"><div class="orbit" aria-hidden="true"></div><div class="phone"><img src="/assets/01-utama.png" width="1080" height="1920" alt="Pratonton halaman Utama dengan pilihan topik, Buku Kesilapan dan ringkasan kemajuan"></div><figcaption>Pratonton antaramuka · data demonstrasi</figcaption></figure></div></section>
<section class="intro wrap" id="cara-belajar"><p class="eyebrow">DARI SATU SOALAN KE PEMAHAMAN</p><div class="section-heading"><h2>Ulang kaji tak berhenti<br>pada markah kuiz.</h2><p>Jawapan yang salah boleh jadi titik mula. Lihat semula kesilapan, baca penerangan dan cuba latihan seterusnya dengan lebih yakin.</p></div><div class="steps-grid"><article><span class="step-label">01 / CUBA</span><h3>Pilih topik, mula menjawab</h3><p>Latihan mengikut semester dan topik memudahkan anda memberi tumpuan pada perkara yang ingin dipelajari.</p></article><article><span class="step-label">02 / FAHAMI</span><h3>Semak sebab di sebalik jawapan</h3><p>Baca penerangan jawapan dan buka Buku Kesilapan untuk meneliti soalan yang memerlukan perhatian.</p></article><article><span class="step-label">03 / ULANG</span><h3>Teruskan dengan latihan berkaitan</h3><p>Latihan Peribadi menggunakan rekod kesilapan untuk membantu anda mengulang kaji kelemahan yang dikenal pasti.</p></article></div></section>
<section class="preview-section" id="pratonton"><div class="wrap"><div class="section-heading"><div><p class="eyebrow">DI DALAM APLIKASI</p><h2>Latihan, semakan dan kemajuan.<br>Semuanya dalam satu tempat.</h2></div><p>Antaramuka yang ringkas membantu anda terus kepada latihan. Paparan ini menggunakan data demonstrasi; rupa sesetengah ciri mungkin berubah mengikut versi.</p></div><div class="screens"><figure><img src="/assets/03-kuiz.png" loading="lazy" width="1080" height="1920" alt="Pratonton soalan kuiz dengan empat pilihan jawapan"><figcaption><span>01</span><div><h3>Jawab kuiz</h3><p>Fokus pada satu soalan pada satu masa.</p></div></figcaption></figure><figure><img src="/assets/05-buku-kesilapan.png" loading="lazy" width="1080" height="1920" alt="Pratonton Buku Kesilapan mengikut topik"><figcaption><span>02</span><div><h3>Ulang soalan yang terlepas</h3><p>Simpan perhatian untuk konsep yang belum jelas.</p></div></figcaption></figure><figure><img src="/assets/06-analitik.png" loading="lazy" width="1080" height="1920" alt="Pratonton analitik prestasi mengikut topik"><figcaption><span>03</span><div><h3>Lihat perkembangan</h3><p>Gunakan rekod latihan untuk merancang ulang kaji.</p></div></figcaption></figure></div></div></section>
<section class="wrap guest-section"><div class="guest-mark" aria-hidden="true">Mula<br><span>dengan satu kuiz.</span></div><div><p class="eyebrow">CUBA TANPA AKAUN</p><h2>Terus belajar.<br>Daftar apabila anda bersedia.</h2><p>Tekan <strong>“Cuba tanpa akaun”</strong> pada halaman Log Masuk untuk memulakan latihan. Kemajuan tetamu disimpan pada telefon dan boleh dipindahkan ke akaun selepas anda mendaftar atau log masuk.</p><p class="small">Jangan nyahpasang aplikasi atau kosongkan datanya sebelum pemindahan selesai. Akaun diperlukan untuk penyegerakan antara peranti, foto profil dan penyertaan ranking. Fungsi dalam talian memerlukan internet.</p><a class="text-link" href="/privacy-policy">Ketahui cara data anda digunakan <span aria-hidden="true">→</span></a></div></section>
<section class="support-section" id="bantuan"><div class="wrap support-grid"><div><p class="eyebrow">BANTUAN & MAKLUMAT</p><h2>Ada soalan?<br>Kami sedia mendengar.</h2><p>Untuk masalah akaun, pertanyaan aplikasi atau laporan kandungan, hubungi pembangun melalui e-mel.</p><a class="contact-link" href="mailto:{MAIL}">{MAIL} <span aria-hidden="true">↗</span></a></div><div class="support-links"><a href="/privacy-policy"><span><strong>Dasar Privasi</strong><small>Data yang disimpan dan pilihan anda.</small></span><span aria-hidden="true">↗</span></a><a href="/terms-of-use"><span><strong>Terma Penggunaan</strong><small>Peraturan menggunakan aplikasi.</small></span><span aria-hidden="true">↗</span></a><a href="/delete-account"><span><strong>Padam Akaun</strong><small>Panduan dalam aplikasi atau melalui e-mel.</small></span><span aria-hidden="true">↗</span></a></div></div></section>
<aside class="wrap disclaimer"><strong>Nota tentang kandungan</strong><p>Soalan dalam aplikasi ialah soalan latihan asal berdasarkan skop sukatan Pengajian Am STPM. Soalan ini bukan soalan peperiksaan sebenar atau soalan rasmi MPM. Rujuk juga sukatan rasmi, buku rujukan dan panduan guru.</p></aside>''')

def legal(name, title, intro, meta, body):
    headings = re.findall(r'<h2[^>]*>(.*?)</h2>', body, flags=re.S)
    toc = []
    for i, text in enumerate(headings, 1):
        label = re.sub(r'\s+', ' ', re.sub('<[^>]+>', '', text)).strip()
        original = re.search(r'<h2[^>]*>' + re.escape(text) + r'</h2>', body, re.S).group()
        body = body.replace(original, f'<h2 id="bahagian-{i}">{text}</h2>', 1)
        toc.append(f'<a href="#bahagian-{i}">{label}</a>')
    page(name, title, intro, f'''<header class="legal-heading"><div class="wrap"><a class="back-link" href="/">← Kembali ke Utama</a><p class="eyebrow">MAKLUMAT APLIKASI</p><h1>{title}</h1><p class="lead">{intro}</p><p class="meta">{meta}</p></div></header><div class="wrap legal-layout"><aside class="contents"><details open><summary>Kandungan halaman</summary><nav aria-label="Kandungan halaman">{''.join(toc)}</nav></details></aside><article class="legal-body">{body}</article></div>''')

for file, title, intro, meta in [
    ('privacy-policy.html', 'Dasar Privasi', 'Cara aplikasi mengumpul, menggunakan, menyimpan dan melindungi data anda.', 'Versi 1.2 · Berkuat kuasa 21 Oktober 2026 · Welljoel Ali @ Walter'),
    ('delete-account.html', 'Padam Akaun', 'Padam akaun dan data berkaitan melalui aplikasi, atau mohon melalui e-mel tanpa perlu memasang semula aplikasi.', 'Pengajian AM STPM Objektif · Welljoel Ali @ Walter'),
]:
    old = (OLD / file).read_text(encoding='utf-8')
    body = re.search(r'<article class="article">\s*<div class="article-container">([\s\S]*?)</div>\s*</article>', old).group(1)
    body = body.replace('href="privacy-policy.html"', 'href="/privacy-policy"').replace('href="delete-account.html"', 'href="/delete-account"')
    legal(file, title, intro, meta, body)

# Extract the approved in-app terms rather than introducing new terms.
dart = (ROOT / 'lib/features/legal/presentation/pages/terms_of_use_page.dart').read_text(encoding='utf-8')
def literals(text):
    return ''.join(re.findall(r"'((?:\\.|[^'\\])*)'", text)).replace('\\n', '\n').replace("\\'", "'")
disclaimer = (ROOT / 'lib/core/constants/app_disclaimer.dart').read_text(encoding='utf-8')
full = literals(disclaimer.split('static const String fullMessage =', 1)[1].split(';', 1)[0])
sections = re.split(r'(?:const )?LegalSectionCard\(', dart)[1:]
assert len(sections) == 13
terms = []
for section in sections:
    n = re.search(r"number: '(\d+)'", section).group(1)
    title = re.search(r"title: '([^']+)'", section).group(1)
    content = []
    for widget, value in re.findall(r'(LegalParagraph|LegalBullet)\(([\s\S]*?)\),', section):
        text = full if 'AppDisclaimer.fullMessage' in value else literals(value)
        content.append(('<p>' if widget == 'LegalParagraph' else '<p class="legal-bullet">• ') + html.escape(text).replace('\n\n', '</p><p>') + '</p>')
    if n == '13':
        content.append(f'<div class="email-box"><strong>Welljoel Ali @ Walter</strong><a href="mailto:{MAIL}">{MAIL}</a></div>')
    terms.append(f'<section class="article-section"><h2>{n}. {title}</h2>{"".join(content)}</section>')
legal('terms-of-use.html', 'Terma Penggunaan', 'Terma penggunaan aplikasi Pengajian AM STPM Objektif.', 'Versi 1.1 · Berkuat kuasa 17 Oktober 2026 · Welljoel Ali @ Walter', ''.join(terms))

page('404.html', 'Halaman tidak ditemui', 'Kembali ke halaman utama Pengajian AM STPM Objektif.', '<section class="wrap not-found"><p class="eyebrow">404</p><h1>Halaman tidak ditemui.</h1><p>Pautan ini mungkin tidak lagi tersedia. Anda boleh kembali ke Utama atau hubungi kami untuk bantuan.</p><a class="button button-primary" href="/">Kembali ke Utama</a></section>')

# Keep the reviewed credential-scrubbing and app handoff logic. The callback
# loads its own stylesheet so the official site's styling remains independent.
callback = (OLD / 'email-confirmed.html').read_text(encoding='utf-8')
callback = callback.replace('https://pengajianam-stpm-legal.navy-rhea-0804.chatgpt.site/email-confirmed', CALLBACK)
callback = callback.replace('/assets/app-logo.png', '/assets/logo.png')
callback = callback.replace('href="/styles.css"', 'href="/confirmation.css"')
(DIST / 'email-confirmed.html').write_text(callback, encoding='utf-8')
shutil.copyfile(OLD / 'email-confirmed.js', DIST / 'email-confirmed.js')
shutil.copyfile(OLD / 'styles.css', DIST / 'confirmation.css')
(DIST / '.well-known').mkdir(exist_ok=True)
shutil.copyfile(OLD / '.well-known/assetlinks.json', DIST / '.well-known/assetlinks.json')
initial_script = re.search(r'<script>([\s\S]*?)</script>', callback).group(1)
script_hash = base64.b64encode(hashlib.sha256(initial_script.encode()).digest()).decode()
(DIST / '_redirects').write_text('/privacy /privacy-policy 301\n/terms /terms-of-use 301\n', encoding='utf-8')
(DIST / '_headers').write_text("""/*
  Content-Security-Policy: default-src 'none'; img-src 'self'; style-src 'self'; script-src 'self' 'sha256-SCRIPT_HASH'; connect-src 'none'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'; upgrade-insecure-requests
  Referrer-Policy: no-referrer
  X-Content-Type-Options: nosniff
  X-Frame-Options: DENY
  Permissions-Policy: camera=(), microphone=(), geolocation=()
""".replace('SCRIPT_HASH', script_hash), encoding='utf-8')
(DIST / 'robots.txt').write_text('User-agent: *\nAllow: /\nDisallow: /email-confirmed\n', encoding='utf-8')
baseline = {name: hashlib.sha256((OLD / name).read_bytes()).hexdigest() for name in ['email-confirmed.html', 'email-confirmed.js', '.well-known/assetlinks.json']}
(HERE / 'existing-auth-baseline.json').write_text(json.dumps(baseline, indent=2) + '\n', encoding='utf-8')
print(f'Built {len(list(DIST.rglob("*")))} entries in {DIST}')
