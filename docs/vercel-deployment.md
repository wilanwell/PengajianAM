# Deployment PWA ke Vercel

Pengguna meluluskan deployment Vercel pada 16 November 2026. Build PWA sedia ada diterbitkan sebagai fail statik menggunakan Build Output API v3; Flutter tidak perlu dipasang pada server Vercel untuk deployment ini.

## Sediakan pakej

```powershell
node tools/build_pwa.mjs
node tools/prepare_vercel.mjs
```

Skrip kedua mengesahkan SHA-256 setiap aset terhadap worker keluaran sebelum menyalin fail. Hanya aset dalam manifest dan `pwa-worker.js` dimasukkan ke `tmp/vercel-pwa/.vercel/output/static`. Fail sumber, draf peribadi, keystore dan konfigurasi pembangunan tidak disalin. Metadata pautan projek CLI dikekalkan di luar output statik.

Konfigurasi routing dihantar dalam `.vercel/output/config.json`: root dan `/auth/callback` membuka app shell; fail yang tiada memulangkan 404 sebenar. Shell/bootstrap/worker menggunakan `no-store`, aset lain meminta revalidation. Service worker aplikasi mengurus cache offline sendiri.

## Terbitkan

CLI yang digunakan: Vercel **65.16.0** daripada pakej rasmi npm.

```powershell
npx --yes vercel@65.16.0 login
npx --yes vercel@65.16.0 link --cwd tmp/vercel-pwa --scope pengajian-am-stpm --project pengajian-am-stpm --yes
npx --yes vercel@65.16.0 deploy --cwd tmp/vercel-pwa --prebuilt --prod --scope pengajian-am-stpm --yes
```

Pilih ruang Vercel pengguna dan projek Pengajian Am yang sama untuk deployment seterusnya. Jangan jalankan deployment source dari akar repo; pakej prebuilt ini disediakan khusus untuk hasil web.

## Selepas URL production diterima

1. Periksa HTTPS, root, worker, font/renderer, MIME `.wasm`, callback dan 404 untuk aset tiada.
2. Tambah URL tepat `https://<domain-production>/auth/callback?flow=confirmation` dan `?flow=recovery` kepada Supabase, secara additive. Kekalkan Site URL serta semua pautan Android dan localhost.
3. Uji browser, guest, pemasangan dan offline pada origin production. Origin baharu mempunyai storan guest berasingan daripada localhost.
4. Rekod URL dan keputusan sebenar di bawah selepas deployment berjaya.

## Rekod semasa

Deployment berjaya pada 16 November 2026:

- **Production:** https://pengajian-am-stpm.vercel.app
- **Ruang/projek:** `pengajian-am-stpm/pengajian-am-stpm`, pelan Hobby.
- **Deployment:** `https://pengajian-am-stpm-c1kc7pcd8-pengajian-am-stpm.vercel.app`
- **Build PWA:** `31d86daf832069a317ad`; 46 aset manifest + worker. Dry-run Vercel menghantar 48 fail termasuk konfigurasi routing, tanpa `.env`, keystore atau bahan peribadi.
- **Pakej:** `tmp/vercel-pwa/.vercel/output`. CLI metadata/auth persekitaran kekal di luar output statik dan dalam direktori yang diabaikan Git.
- **Semakan HTTP awam:** semua 46 aset sepadan tepat SHA-256; root/callback/worker HTTP 200 dan `no-store`; `.wasm` disajikan sebagai `application/wasm`; aset tiada dan `.env.local` memulangkan HTTP 404. Bukti: `tmp/vercel-live-verification.json`.
- **Browser:** halaman login dan guest production dibuka, katalog topik dimuatkan dan status `Latihan tetamu sedia offline` dipaparkan.
- **Supabase:** callback confirmation/recovery domain production ditambah; jumlah allowlist kini 6. Site URL serta pautan Android/localhost dikekalkan. Gunakan production alias stabil di atas untuk aliran akaun; URL deployment sementara tidak ditambah kepada allowlist.
- **Ujian:** 23 ujian Node PWA/deployment lulus. Review bebas menemukan risiko junction pada staging; ujian regresi gagal dahulu, kemudian lulus selepas laluan canonical disahkan sebelum pembersihan rekursif. Pakej berjaya dijana semula dengan pautan projek dikekalkan; tiada perubahan pada aset aplikasi yang telah diterbitkan.

Deployment ini dihantar melalui CLI. Auto-deploy daripada GitHub belum disambungkan. Untuk perubahan Flutter/aset, bina semula, sediakan pakej dan deploy dengan arahan di atas. Data dinamik kekal di backend Supabase sedia ada.

### Susulan reset PWA — 17 November 2026

Build `cc798afe1c2db3c3d862` diterbitkan sebagai `https://pengajian-am-stpm-b93z1x0kn-pengajian-am-stpm.vercel.app` dan alias production dikemas kini. Semakan awam mengesahkan semua 46 aset SHA-256, routing, MIME serta header. 708 ujian Flutter, 25 ujian Node dan analyzer lulus. Callback kini menyokong proof recovery e-mel merentas browser dan memintas runtime cache lama khusus pada entrypoint authentication. Selepas deployment, template `supabase/templates/recovery.html` disimpan dalam Supabase; subject, Site URL, redirect allowlist dan pautan Android dikekalkan. Butiran serta status ujian pengguna: `docs/production-account-test-2026-11-16.md`.

Penghantaran e-mel pengesahan/reset sebenar dan pemasangan iPhone masih perlu diuji pada domain production menggunakan akaun/peranti pengguna. Sesi localhost tidak berpindah secara automatik ke domain baharu; log masuk semula apabila diperlukan.

Rujukan: https://vercel.com/docs/cli/deploy dan https://vercel.com/docs/build-output-api/configuration
